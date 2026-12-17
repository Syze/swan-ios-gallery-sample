import UIKit
import Vision

/// A photo with other people in it, cropped to the shopper with the others painted out (the
/// `groupCrop*` values in `GallerySettings.swift`). The crop is framed on the shopper's body joints and face,
/// so the usual gates and scores read it as a photo of one person; the full photo is what the page shows
/// and uploads. Vision separates at most four people, and its masks are clean for the person in front and
/// rough for anyone behind, so the crop is framed on joints, not on the mask.
enum GroupCrop {

    struct Result {
        /// The crop, upright, with every other person's pixels flat grey.
        let image: CGImage
        /// Where the crop sits in the upright render (pixels, y down).
        let box: CGRect
        /// The box around the shopper's joints and face the crop was framed on, before the margin and the
        /// 3:4 widening (pixels, y down).
        let framed: CGRect
        /// The photo cut on the one side the other bodies stand, full height (pixels, y down) — see
        /// `uploadCropEdge`. Nil when bodies stand on both sides or over the shopper (the tight box then).
        let edge: CGRect?
        /// People Vision separated in the photo (at most four).
        let people: Int
        /// Share of someone else's pixels over the torso band and the leg band; nil when unread.
        let torsoCovered: Double?
        let legsCovered: Double?
    }

    typealias Joint = VNHumanBodyPoseObservation.JointName
    static let headJoints: [Joint] = [.nose, .leftEye, .rightEye, .leftEar, .rightEar]
    static let allJoints: [Joint] = headJoints + [.neck, .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist,
                                                 .root, .leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle]
    /// Joints at this confidence frame the crop.
    static let jointForBox: Float = 0.3
    /// Joints at this confidence bound the covered bands.
    static let jointForBands: Float = 0.1
    /// Other people become this flat grey, which the segmenter and the labels read as nothing.
    static let paintGrey: UInt8 = 128
    /// The crop is widened or heightened toward this aspect when the photo allows.
    static let aspect: CGFloat = 3.0 / 4.0

    /// The shopper's crop from an upright render, or nil with the reason in `trace["why"]`:
    /// no mask under the face, two faces on one mask (Vision merged two people), no body on the face,
    /// or someone else over the torso or legs. `face` and `faces` are Vision's normalised boxes.
    static func shopper(in image: CGImage, face: CGRect, faces: [CGRect], trace: inout [String: Any]) -> Result? {
        let w = image.width, h = image.height
        guard let (mask, count) = instanceMasks(image), count > 0 else { trace["why"] = "Vision found no person to mask"; return nil }
        trace["people"] = count
        let capHit = count >= 4

        // The mask under each face's centre: the shopper's, and how many faces share it.
        func maskUnder(_ box: CGRect) -> Int {
            let x = min(max(Int(box.midX * CGFloat(w)), 0), w - 1), y = min(max(Int((1 - box.midY) * CGFloat(h)), 0), h - 1)
            return Int(mask[y * w + x])
        }
        let id = maskUnder(face)
        guard id != 0 else { trace["why"] = "no mask under the shopper's face"; return nil }
        let facesOnMask = faces.filter { maskUnder($0) == id }.count
        guard facesOnMask == 1 else { trace["why"] = "merged: \(facesOnMask) faces on the shopper's mask"; return nil }

        // The body on the face, as `bodyCheck` picks it.
        let pose = VNDetectHumanBodyPoseRequest()
        try? VNImageRequestHandler(cgImage: image, orientation: .up, options: [:]).perform([pose])
        guard let body = bodyOn(face, bodies: pose.results ?? []) else { trace["why"] = "no body on the shopper's face"; return nil }

        // Someone else over the torso or the legs: the body score would read them, not the shopper.
        let everyone = capHit ? peopleMask(image) : []
        let cover = covered(body, id: id, mask: mask, people: everyone, capHit: capHit, in: image)
        if let t = cover.torso { trace["torsoCovered"] = (t * 100).rounded() / 100 }
        if let l = cover.legs { trace["legsCovered"] = (l * 100).rounded() / 100 }
        if (cover.torso ?? 0) > ViewController.groupCropCoveredLine || (cover.legs ?? 0) > ViewController.groupCropCoveredLine {
            trace["why"] = "covered by someone else (line \(ViewController.groupCropCoveredLine))"
            return nil
        }

        let framed = jointBox(body, face: face, in: image)
        let box = cropBox(for: framed, in: image)
        let edge = ViewController.uploadCropEdge ? edgeBox(id: id, mask: mask, people: everyone, capHit: capHit, framed: framed, in: image, trace: &trace) : nil
        guard let painted = painted(image, mask: mask, people: everyone, keep: id,
                                    frame: framed.insetBy(dx: -framed.width * 0.05, dy: -framed.height * 0.05), capHit: capHit),
              let crop = painted.cropping(to: box) else { trace["why"] = "the crop could not be drawn"; return nil }
        trace["crop"] = [Int(box.minX), Int(box.minY), Int(box.width), Int(box.height)]
        return Result(image: crop, box: box, framed: framed, edge: edge, people: count, torsoCovered: cover.torso, legsCovered: cover.legs)
    }

    /// The photo cut on the one side the other bodies stand, or nil for the tight box — see `uploadCropEdge`.
    /// Each column of the photo is read for how much of its height the shopper's mask fills and how much
    /// anyone else's does; a column over `uploadCropEdgeBodyLine` is a body. With the four-person cap hit,
    /// the pixels of the people the masks could not separate count as others outside the shopper's own
    /// mask widened sideways, since that mask is rough at its edge. `trace["edge"]` says what was read.
    static func edgeBox(id: Int, mask: [UInt8], people: [UInt8], capHit: Bool, framed: CGRect, in image: CGImage, trace: inout [String: Any]) -> CGRect? {
        let w = image.width, h = image.height
        let line = ViewController.uploadCropEdgeBodyLine
        var own = [Int](repeating: 0, count: w), others = [Int](repeating: 0, count: w)
        let grow = max(2, w / 100)
        var near = [Bool](repeating: false, count: w)
        for y in 0..<h {
            let row = y * w
            if capHit {
                for x in 0..<w { near[x] = false }
                for x in 0..<w where Int(mask[row + x]) == id { for xx in max(0, x - grow)...min(w - 1, x + grow) { near[xx] = true } }
            }
            for x in 0..<w {
                let m = Int(mask[row + x])
                if m == id { own[x] += 1 }
                else if m != 0 || (capHit && people[row + x] != 0 && !near[x]) { others[x] += 1 }
            }
        }
        func isBody(_ n: Int) -> Bool { Double(n) / Double(h) > line }
        let core = (0..<w).filter { isBody(own[$0]) }
        guard let coreL = core.first, let coreR = core.last else { trace["edge"] = "no body columns"; return nil }
        let centre = (coreL + coreR) / 2
        var leftCut: Int?, rightCut: Int?
        var x = centre; while x >= 0 { if isBody(others[x]) { leftCut = x; break }; x -= 1 }
        x = centre; while x < w { if isBody(others[x]) { rightCut = x; break }; x += 1 }
        let overlapped = Double((coreL...coreR).filter { isBody(others[$0]) }.count) / Double(coreR - coreL + 1)
        if overlapped > ViewController.uploadCropEdgeOverlap { trace["edge"] = "middle: a body over \(Int(overlapped * 100))% of the shopper"; return nil }
        if leftCut != nil && rightCut != nil { trace["edge"] = "middle: bodies both sides"; return nil }
        let gap = Int(CGFloat(w) * ViewController.uploadCropEdgeGap)
        var x0 = leftCut.map { $0 + gap + 1 } ?? 0, x1 = rightCut.map { $0 - gap - 1 } ?? (w - 1)
        // The cut never takes the shopper: it stays outside the box around their joints plus the tight
        // box's own side margin (`uploadCropSideMargin`), so an arm around a friend, or a friend's body
        // reaching past the shopper's shoulder, moves the cut out to the shopper's edge and keeps the
        // slice of the friend the tight box would keep too. Full height and the far side stay.
        let keep = Int(framed.width * ViewController.uploadCropSideMargin)
        let shopperL = max(0, Int(framed.minX) - keep), shopperR = min(w - 1, Int(framed.maxX) + keep)
        var moved = ""
        if x0 > shopperL { x0 = shopperL; moved = ", cut moved out to the shopper's box" }
        if x1 < shopperR { x1 = shopperR; moved = ", cut moved out to the shopper's box" }
        trace["edge"] = (leftCut != nil ? "others on the left" : rightCut != nil ? "others on the right" : "nobody beside") + moved
        // Full height, or the tight box's rows — see `uploadCropEdgeFullHeight`.
        var y0 = 0, y1 = h - 1
        if !ViewController.uploadCropEdgeFullHeight {
            y0 = max(0, Int(framed.minY - framed.height * ViewController.uploadCropHeadRoom))
            y1 = min(h - 1, Int(framed.maxY + framed.height * ViewController.uploadCropFootRoom))
        }
        let box = CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
        // Checked, not trusted: the face and every read joint must sit inside; the tight box otherwise.
        guard holdsShopper(box, framed: framed) else { trace["edge"] = "refused: face or joints outside the cut"; return nil }
        return box
    }

    /// Whether a box that will be shown and sent holds the shopper's face and every joint read at
    /// `jointForBox` — the framed box — so a crop can never cut into them, whatever rule drew it.
    static func holdsShopper(_ box: CGRect, framed: CGRect) -> Bool {
        box.insetBy(dx: -1, dy: -1).contains(framed)
    }

    // MARK: - Masks

    /// Vision's per-person masks at the image's size, 0 = nobody, 1… = a person. Each mask is scaled to the
    /// image by Vision itself (`generateScaledMaskForImage`): the small `instanceMask` resampled by hand
    /// does not line up with the pixels.
    static func instanceMasks(_ image: CGImage) -> (mask: [UInt8], people: Int)? {
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        let request = VNGeneratePersonInstanceMaskRequest()
        try? handler.perform([request])
        guard let observation = request.results?.first else { return nil }
        let w = image.width, h = image.height
        var mask = [UInt8](repeating: 0, count: w * h)
        for id in observation.allInstances.sorted() {
            guard let pb = try? observation.generateScaledMaskForImage(forInstances: IndexSet(integer: id), from: handler) else { continue }
            CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
            let mw = CVPixelBufferGetWidth(pb), mh = CVPixelBufferGetHeight(pb), rowBytes = CVPixelBufferGetBytesPerRow(pb)
            guard let base = CVPixelBufferGetBaseAddress(pb) else { continue }
            let floats = CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_OneComponent32Float
            for y in 0..<h {
                let row = base.advanced(by: (y * mh / h) * rowBytes)
                for x in 0..<w where mask[y * w + x] == 0 {
                    let mx = x * mw / w
                    let on = floats ? row.assumingMemoryBound(to: Float.self)[mx] >= 0.5 : row.assumingMemoryBound(to: UInt8.self)[mx] >= 128
                    if on { mask[y * w + x] = UInt8(id) }
                }
            }
        }
        return (mask, observation.allInstances.count)
    }

    /// Vision's one mask for everyone (no limit on how many), at the image's size: 1 = a person. Read only
    /// when the four-person cap was hit, for the people the per-person masks could not separate.
    static func peopleMask(_ image: CGImage) -> [UInt8] {
        let w = image.width, h = image.height
        var mask = [UInt8](repeating: 0, count: w * h)
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .balanced
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        try? VNImageRequestHandler(cgImage: image, orientation: .up, options: [:]).perform([request])
        guard let pb = request.results?.first?.pixelBuffer else { return mask }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let mw = CVPixelBufferGetWidth(pb), mh = CVPixelBufferGetHeight(pb), rowBytes = CVPixelBufferGetBytesPerRow(pb)
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return mask }
        let p = base.assumingMemoryBound(to: UInt8.self)
        for y in 0..<h { let my = y * mh / h; for x in 0..<w where p[my * rowBytes + x * mw / w] >= 128 { mask[y * w + x] = 1 } }
        return mask
    }

    // MARK: - The shopper's body

    /// The body whose head joints sit on `face`, as `bodyCheck` picks it.
    static func bodyOn(_ face: CGRect, bodies: [VNHumanBodyPoseObservation]) -> VNHumanBodyPoseObservation? {
        let zone = face.insetBy(dx: -face.width * ViewController.bodyFaceMargin, dy: -face.height * ViewController.bodyFaceMargin)
        let onFace = { (body: VNHumanBodyPoseObservation) in
            headJoints.compactMap { try? body.recognizedPoint($0) }
                .filter { $0.confidence >= ViewController.bodyJointConfidence && zone.contains($0.location) }.count
        }
        guard let best = bodies.max(by: { onFace($0) < onFace($1) }), onFace(best) > 0 else { return nil }
        return best
    }

    /// A joint in pixels, y down.
    static func pixel(_ body: VNHumanBodyPoseObservation, _ joint: Joint, _ confidence: Float, in image: CGImage) -> CGPoint? {
        guard let p = try? body.recognizedPoint(joint), p.confidence >= confidence else { return nil }
        return CGPoint(x: p.location.x * CGFloat(image.width), y: (1 - p.location.y) * CGFloat(image.height))
    }

    /// The box around the body's joints and the face, in pixels: what the crop is framed on.
    static func jointBox(_ body: VNHumanBodyPoseObservation, face: CGRect, in image: CGImage) -> CGRect {
        var box = CGRect(x: face.minX * CGFloat(image.width), y: (1 - face.maxY) * CGFloat(image.height),
                         width: face.width * CGFloat(image.width), height: face.height * CGFloat(image.height))
        for joint in allJoints {
            if let p = pixel(body, joint, jointForBox, in: image) { box = box.union(CGRect(origin: p, size: CGSize(width: 1, height: 1))) }
        }
        return box
    }

    /// Share of other people's pixels in the torso band (shoulders to hips) and the leg band (hips to the
    /// feet, or the knees), each widened by a quarter of the shoulder width on both sides.
    static func covered(_ body: VNHumanBodyPoseObservation, id: Int, mask: [UInt8], people: [UInt8], capHit: Bool,
                        in image: CGImage) -> (torso: Double?, legs: Double?) {
        let c = jointForBands
        guard let lS = pixel(body, .leftShoulder, c, in: image), let rS = pixel(body, .rightShoulder, c, in: image),
              let lH = pixel(body, .leftHip, c, in: image), let rH = pixel(body, .rightHip, c, in: image) else { return (nil, nil) }
        let pad = abs(lS.x - rS.x) / 4
        let grow = max(2, Int(abs(lS.x - rS.x) / 8))
        func share(_ r: CGRect) -> Double? {
            let r = r.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height)).integral
            guard r.width >= 2, r.height >= 2 else { return nil }
            var others = 0
            for y in Int(r.minY)..<Int(r.maxY) { for x in Int(r.minX)..<Int(r.maxX) {
                if isOther(x, y, id: id, mask: mask, people: people, capHit: capHit, grow: grow, w: image.width, h: image.height) { others += 1 }
            } }
            return Double(others) / Double(r.width * r.height)
        }
        let torso = CGRect(x: min(lS.x, rS.x, lH.x, rH.x) - pad, y: min(lS.y, rS.y),
                           width: max(lS.x, rS.x, lH.x, rH.x) - min(lS.x, rS.x, lH.x, rH.x) + 2 * pad, height: max(lH.y, rH.y) - min(lS.y, rS.y))
        let feet = [pixel(body, .leftAnkle, c, in: image), pixel(body, .rightAnkle, c, in: image),
                    pixel(body, .leftKnee, c, in: image), pixel(body, .rightKnee, c, in: image)].compactMap { $0 }
        guard let bottom = feet.map(\.y).max() else { return (share(torso), nil) }
        let xs = feet.map(\.x) + [lH.x, rH.x]
        let legs = CGRect(x: xs.min()! - pad, y: max(lH.y, rH.y), width: xs.max()! - xs.min()! + 2 * pad, height: bottom - max(lH.y, rH.y))
        return (share(torso), share(legs))
    }

    /// Someone else's pixel: another person's own mask always; a person Vision could not separate (it stops
    /// at four) only when that cap was hit, and only outside the shopper's own mask widened by `grow`
    /// pixels, since the per-person mask is rough at its edge.
    static func isOther(_ x: Int, _ y: Int, id: Int, mask: [UInt8], people: [UInt8], capHit: Bool, grow: Int, w: Int, h: Int) -> Bool {
        let m = Int(mask[y * w + x])
        if m != 0 { return m != id }
        guard capHit, people[y * w + x] != 0 else { return false }
        for dy in -grow...grow { for dx in -grow...grow {
            let xx = x + dx, yy = y + dy
            if xx >= 0, yy >= 0, xx < w, yy < h, Int(mask[yy * w + xx]) == id { return false }
        } }
        return true
    }

    // MARK: - The crop

    /// The crop box: the framed box plus `groupCropMargin`, widened or heightened toward 3:4, kept inside the photo.
    static func cropBox(for box: CGRect, in image: CGImage) -> CGRect {
        var r = box.insetBy(dx: -box.width * ViewController.groupCropMargin, dy: -box.height * ViewController.groupCropMargin)
        if r.width / r.height < aspect { let w = r.height * aspect; r = CGRect(x: r.midX - w / 2, y: r.minY, width: w, height: r.height) }
        else { let h = r.width / aspect; r = CGRect(x: r.minX, y: r.midY - h / 2, width: r.width, height: h) }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        if r.minX < 0 { r.origin.x = 0 }
        if r.minY < 0 { r.origin.y = 0 }
        if r.maxX > bounds.maxX { r.origin.x = bounds.maxX - r.width }
        if r.maxY > bounds.maxY { r.origin.y = bounds.maxY - r.height }
        return r.intersection(bounds).integral
    }

    /// The photo with every other person's pixels painted flat grey. With the cap hit, people the masks
    /// could not separate are painted too, outside `frame`.
    static func painted(_ image: CGImage, mask: [UInt8], people: [UInt8], keep: Int, frame: CGRect, capHit: Bool) -> CGImage? {
        let w = image.width, h = image.height
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        // The context keeps a pointer into the buffer, so it lives and is read within this one scope.
        return rgba.withUnsafeMutableBytes { bytes -> CGImage? in
            guard let base = bytes.baseAddress,
                  let ctx = CGContext(data: base, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            let p = base.assumingMemoryBound(to: UInt8.self)
            // The bitmap's first row is the top of the image, like the mask's.
            for y in 0..<h { for x in 0..<w {
                let m = mask[y * w + x]
                let other = (m != 0 && Int(m) != keep) || (capHit && m == 0 && people[y * w + x] != 0 && !frame.contains(CGPoint(x: x, y: y)))
                if other { let i = (y * w + x) * 4; p[i] = paintGrey; p[i + 1] = paintGrey; p[i + 2] = paintGrey }
            } }
            return ctx.makeImage()
        }
    }
}
