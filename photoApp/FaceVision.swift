// Swan Gallery Pick — Vision helpers: loading photos, the selfie check, matching and the body check.

import UIKit
import Photos
import Vision

extension ViewController {

    // MARK: - Data URIs

    /// Decodes a `data:image/jpeg;base64,...` string.
    static func image(fromDataURI uri: String) -> UIImage? {
        guard let data = data(fromDataURI: uri) else { return nil }
        return UIImage(data: data).map(upright)
    }

    /// The bytes of a `data:...;base64,...` string: everything after the first comma, base64-decoded.
    static func data(fromDataURI uri: String) -> Data? {
        guard let comma = uri.firstIndex(of: ",") else { return nil }
        return Data(base64Encoded: String(uri[uri.index(after: comma)...]))
    }

    /// The photo redrawn so its pixels are the right way up: Vision returns boxes
    /// for the upright picture while `crop` cuts raw pixels. After this all is `.up`.
    nonisolated static func upright(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    // MARK: - Loading photos

    /// Render size for every photo in the scan. `minFacePixels` is expressed in
    /// these pixels, so the two must be changed together.
    static let loadPixels: CGFloat = 1536

    /// A face narrower than this, in the scan's render, is embedded from a larger
    /// render, where the landmarks align better. In practice full-length photos.
    static let fullResFaceBelow: CGFloat = 224

    /// The size of that second render. Capped rather than the whole original: a 48MP
    /// photo decoded in full is about 190MB, and this happens in the middle of a scan.
    static let fullResPixels: CGFloat = 4096

    /// What one photo load found, as a value, so a photo can be decoded on another
    /// queue (the next photo decodes while Vision works on this one) and its outcome applied on the scan queue.
    struct LoadResult {
        var image: UIImage?
        var note = ""
        var localCopy = false
        var thumbnail: UIImage?
        /// Came down from iCloud in this scan, so a bigger copy must come the same way.
        var fromCloud = false
        /// Photos flagged the asset as in iCloud on the network-off request: a bigger copy
        /// than the phone's reduced one has to be fetched (`cloudLargerForPhoneCopy`).
        var inCloud = false
        /// Why an iCloud fetch returned nothing: `diskFull`, `timedOut` or `other`,
        /// so analytics can tell a full phone from a slow connection.
        var cloudFailure: String?
    }
    /// Carries a `LoadResult` from the queue that decoded it to the scan queue.
    final class LoadBox { var result: LoadResult? }

    /// Copies a load's outcome onto the controller's `lastLoad…` state.
    func applyLoad(_ loaded: LoadResult?) {
        lastLoadNote = loaded?.note ?? ""
        lastLoadLocalCopy = loaded?.localCopy ?? false
        lastLoadFromCloud = loaded?.fromCloud ?? false
        lastLoadThumbnail = loaded?.thumbnail
    }

    /// Loads a photo from the phone, network off, and records the outcome on the controller.
    func loadPhoto(asset: PHAsset, pixels: CGFloat = ViewController.loadPixels) -> UIImage? {
        let loaded = loadPhotoResult(asset: asset, pixels: pixels)
        applyLoad(loaded)
        return loaded.image
    }

    /// The load itself, touching no state on the controller. Never downloads from
    /// iCloud; an iCloud-only photo falls back to the phone's smaller copy.
    func loadPhotoResult(asset: PHAsset, pixels: CGFloat = ViewController.loadPixels) -> LoadResult {
        var out = LoadResult()
        // `.highQualityFormat` and `.exact` matter: the fast modes hand back whatever
        // is cached, often a tiny thumbnail, and the face model then reads blur.
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = false
        options.isSynchronous = true

        let target = CGSize(width: pixels, height: pixels)
        var result: UIImage?
        var inCloud = false
        PHImageManager.default().requestImage(for: asset, targetSize: target, contentMode: .aspectFit, options: options) { image, info in
            result = image
            inCloud = info?[PHImageResultIsInCloudKey] as? Bool ?? false
        }

        out.inCloud = inCloud
        if result == nil {
            out.note = inCloud ? "in iCloud, no copy on the phone" : "not flagged as iCloud"
        }
        if result == nil && inCloud {
            // iCloud-only: "Optimise iPhone Storage" usually keeps a screen-sized copy.
            // `.opportunistic` may answer more than once; the largest is kept, the wait
            // is bounded by `localCopyWait`, and a copy under `minLocalCopyPixels` is refused.
            let local = PHImageRequestOptions()
            local.deliveryMode = .opportunistic
            local.resizeMode = .exact
            local.isNetworkAccessAllowed = false
            local.isSynchronous = false
            let done = DispatchSemaphore(value: 0)
            var best: UIImage?
            PHImageManager.default().requestImage(for: asset, targetSize: target, contentMode: .aspectFit, options: local) { image, info in
                if let image, let cg = image.cgImage,
                   max(cg.width, cg.height) > (best?.cgImage.map { max($0.width, $0.height) } ?? 0) {
                    best = image
                }
                let degraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
                let cancelled = info?[PHImageCancelledKey] as? Bool ?? false
                let failed = info?[PHImageErrorKey] != nil
                // The degraded answer is followed by another; anything else is final.
                if !degraded || cancelled || failed { done.signal() }
            }
            _ = done.wait(timeout: .now() + Self.localCopyWait)

            if let best, let cg = best.cgImage {
                let longest = max(cg.width, cg.height)
                if longest >= Self.minLocalCopyPixels {
                    result = best
                    out.localCopy = true
                } else {
                    out.note = "in iCloud, phone copy only \(longest)px — under \(Self.minLocalCopyPixels)"
                    out.thumbnail = best
                }
            }
        }

        out.image = result.map(Self.upright)
        return out
    }

    /// The download itself, touching no state on the controller, so it can run on a
    /// download queue while the scan goes on.
    func loadFromCloudResult(asset: PHAsset, pixels: CGFloat, timeout: DispatchTimeInterval) -> LoadResult {
        var out = LoadResult()
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false

        let done = DispatchSemaphore(value: 0)
        var result: UIImage?
        var error: NSError?
        let request = PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: pixels, height: pixels),
                                                            contentMode: .aspectFit, options: options) { image, info in
            // High quality delivers once, when it is final.
            if info?[PHImageResultIsDegradedKey] as? Bool != true {
                result = image
                error = info?[PHImageErrorKey] as? NSError
                done.signal()
            }
        }
        if done.wait(timeout: .now() + timeout) == .timedOut {
            PHImageManager.default().cancelImageRequest(request)
            out.note = "iCloud download timed out"
            out.cloudFailure = "timedOut"
            return out
        }
        if result == nil {
            // CloudPhotoLibraryErrorDomain 1005 is a nearly full phone: Photos will not
            // download anything until space is freed, so no retry helps.
            let diskFull = error.map { $0.domain == "CloudPhotoLibraryErrorDomain" && $0.code == 1005 } ?? false
            out.cloudFailure = diskFull ? "diskFull" : "other"
            out.note = "iCloud download failed" + (error.map { " — \(diskFull ? "disk space very low" : $0.localizedDescription) (\($0.domain) \($0.code))" } ?? "")
        }
        out.image = result.map(Self.upright)
        out.fromCloud = true
        return out
    }

    // MARK: - iCloud candidate checks

    /// What a thumbnail or small copy looked like to the iCloud shape tests, with the reason
    /// for the scan report (`why`) and the numbers behind it.
    struct ShapeRead {
        let passes: Bool
        let why: String
        /// Faces found (selfie shape) or people found (full-length shape), bystanders included.
        let found: Int
        /// The widest face's share of the width (selfie shape) or the tallest person's share
        /// of the height (full-length shape).
        let size: CGFloat
    }

    /// Whether a thumbnail shows one face filling the frame, the shape of a selfie,
    /// by the same rules as the real selfie gate (`bystanderRatio`, `selfieFaceRatio`).
    func isSelfieShaped(_ image: UIImage) -> Bool { selfieShape(image).passes }

    func selfieShape(_ image: UIImage) -> ShapeRead {
        guard let cgImage = image.cgImage else { return ShapeRead(passes: false, why: "unreadable", found: 0, size: 0) }
        let request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: cgImage, orientation: Self.cgOrientation(image.imageOrientation), options: [:])
            .perform([request])
        guard let faces = request.results, !faces.isEmpty else { return ShapeRead(passes: false, why: "no face", found: 0, size: 0) }
        let mainWidth = faces.map(\.boundingBox.width).max() ?? 0
        let ratio = Self.faceRatio(boxWidth: mainWidth, in: cgImage)
        let company = faces.filter { $0.boundingBox.width >= mainWidth * Self.bystanderRatio }
        let size = String(format: "%.2f", ratio)
        if company.count != 1 { return ShapeRead(passes: false, why: "\(company.count) faces", found: faces.count, size: ratio) }
        if ratio < Self.selfieFaceRatio { return ShapeRead(passes: false, why: "face \(size) of the width, under \(Self.selfieFaceRatio)", found: faces.count, size: ratio) }
        return ShapeRead(passes: true, why: "one face \(size) of the width", found: faces.count, size: ratio)
    }

    /// Whether a thumbnail shows one person standing tall in the frame, the shape of a
    /// full-length photo. Whose body it is, the download and the face match decide.
    func isFullLengthShaped(_ image: UIImage) -> Bool { fullLengthShape(image).passes }

    func fullLengthShape(_ image: UIImage) -> ShapeRead {
        guard let cgImage = image.cgImage else { return ShapeRead(passes: false, why: "unreadable", found: 0, size: 0) }
        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = false
        try? VNImageRequestHandler(cgImage: cgImage, orientation: Self.cgOrientation(image.imageOrientation), options: [:])
            .perform([request])
        guard let people = request.results, !people.isEmpty else { return ShapeRead(passes: false, why: "nobody found", found: 0, size: 0) }
        let tallest = people.map(\.boundingBox.height).max() ?? 0
        let company = people.filter { $0.boundingBox.height >= tallest * Self.bystanderRatio }
        let size = String(format: "%.2f", tallest)
        if company.count != 1 { return ShapeRead(passes: false, why: "\(company.count) people", found: people.count, size: tallest) }
        if tallest < Self.cloudPersonHeight { return ShapeRead(passes: false, why: "person \(size) of the height, under \(Self.cloudPersonHeight)", found: people.count, size: tallest) }
        return ShapeRead(passes: true, why: "one person \(size) of the height", found: people.count, size: tallest)
    }

    /// Second look at a candidate on its small copy before the full download: at
    /// most one face, and the same shape test as the thumbnail, now with pixels
    /// enough to tell a group from one person.
    func cloudPreviewPasses(_ image: UIImage, kind: String) -> (passes: Bool, note: String, faceRatio: CGFloat, look: String, width: Int, height: Int) {
        guard let cgImage = image.cgImage else { return (false, "unreadable", 0, "unsure", 0, 0) }
        let size = (width: cgImage.width, height: cgImage.height)
        // Shared under limited access: fetched whatever it looks like — see `limitedDownloadsAll`.
        let faces = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: cgImage, orientation: Self.cgOrientation(image.imageOrientation), options: [:])
            .perform([faces])
        let faceCount = faces.results?.count ?? 0
        let faceRatio = faces.results?.map(\.boundingBox.width).max() ?? 0
        if kind == "shared" { return (true, "shared by the user", faceRatio, "unsure", size.width, size.height) }
        guard faceCount <= 1 else { return (false, "\(faceCount) faces", faceRatio, "unsure", size.width, size.height) }
        let shape = kind == "selfie" ? selfieShape(image) : fullLengthShape(image)
        // What the small copy looks like, for the download order — see `cloudTypeFromPreview`:
        // narrow shoulders say side; wide shoulders with the face to the camera say front;
        // anything else, three-quarter looks included, is unsure and fetched like a side.
        var look = kind == "selfie" ? "selfie" : "unsure"
        if shape.passes, kind != "selfie", Self.cloudTypeFromPreview {
            let body = bodyCheck(in: cgImage, orientation: Self.cgOrientation(image.imageOrientation), face: faces.results?.first?.boundingBox)
            let yaw = faces.results?.first?.yaw?.doubleValue ?? 0
            if let spread = body.shoulderSpread {
                if spread < Self.sideShoulderSpread { look = "side" }
                else if spread >= Self.threeQuarterShoulderSpread, abs(yaw) < Self.cloudPreviewFrontYaw { look = "front" }
            }
        }
        return (shape.passes, shape.passes ? "\(faceCount) face" : "\(faceCount) face, not one standing person: \(shape.why)", faceRatio, look, size.width, size.height)
    }

    // MARK: - Selfie check

    /// The largest face Vision finds, or nil.
    func largestFace(in cgImage: CGImage, orientation: CGImagePropertyOrientation) -> VNFaceObservation? {
        let request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:]).perform([request])
        return request.results?.max {
            $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height
        }
    }

    /// Why a selfie cannot be the reference, or nil when it can. Faces under
    /// `bystanderRatio` of the largest are ignored, as in the scan.
    func selfieRejection(in image: UIImage) -> (error: String, note: String)? {
        guard let cgImage = image.cgImage else { return nil }

        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: Self.cgOrientation(image.imageOrientation),
            options: [:]
        )
        try? handler.perform([request])

        let faces = request.results ?? []
        guard let main = faces.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else { return nil }

        let others = faces.filter { $0 !== main && $0.boundingBox.width >= main.boundingBox.width * Self.bystanderRatio }
        if !others.isEmpty {
            return ("several-faces-in-selfie", "\(others.count + 1) faces in frame")
        }

        // MediaPipe on the head crop, as the scan reads it.
        // The crop is cut from the stored bitmap, so only an upright image is read.
        var expression: FaceExpression?
        if image.imageOrientation == .up {
            let rect = MuseScore.headBox(main.boundingBox).pixels(in: cgImage).integral
            if let crop = cgImage.cropping(to: rect) { expression = FaceExpression.read(headCrop: crop) }
        }
        if let e = expression, let yaw = e.headYaw, let pitch = e.headPitch {
            let off = Self.gazeOff(e)
            if Double(abs(yaw)) > Self.selfieMaxYawDegrees {
                return ("selfie-not-frontal", String(format: "head turned, yaw %.0f° (limit %.0f°)", abs(yaw), Self.selfieMaxYawDegrees))
            }
            if Double(abs(pitch)) > Self.selfieMaxPitchDegrees {
                return ("selfie-not-frontal", String(format: "head tilted, pitch %.0f° (limit %.0f°)", abs(pitch), Self.selfieMaxPitchDegrees))
            }
            if let off, off >= Self.selfieMaxGazeDegrees {
                return ("selfie-not-frontal", String(format: "eyes %.0f° off the camera (limit %.0f°)", off, Self.selfieMaxGazeDegrees))
            }
            return nil
        }

        // Without a MediaPipe read, Vision's own yaw and pitch.
        let degrees = { (angle: NSNumber?) -> Double? in angle.map { abs($0.doubleValue) * 180 / .pi } }
        if let yaw = degrees(main.yaw), yaw > Self.selfieMaxYawDegrees {
            return ("selfie-not-frontal", String(format: "head turned, yaw %.0f° (limit %.0f°)", yaw, Self.selfieMaxYawDegrees))
        }
        if let pitch = degrees(main.pitch), pitch > Self.selfieMaxPitchDegrees {
            return ("selfie-not-frontal", String(format: "head tilted, pitch %.0f° (limit %.0f°)", pitch, Self.selfieMaxPitchDegrees))
        }
        return nil
    }

    // MARK: - Matching

    /// Why a photo did or did not produce a score. The outcomes are mutually
    /// exclusive and each has its own tally.
    enum PhotoOutcome {
        case noFace
        case group(faceCount: Int)
        case faceTooSmall(pixels: Int)
        case otherPeople(body: BodyCheck)
        /// An animal beside the shopper, read like a second person.
        case animal(label: String, body: BodyCheck)
        case notFullBody(body: BodyCheck)
        case scored(distances: [Float], body: BodyCheck, type: PhotoType, museScore: MuseScore?)
    }

    /// What the Muse score needs for one matched photo: expression and labels from the
    /// head crop, a hand over the face, and the outfit.
    func museContext(face: VNFaceObservation, in image: CGImage, handler: VNImageRequestHandler, readCover: Bool = false)
        -> (expression: FaceExpression?, labels: [String: Float], handOnFace: Bool, handNearFace: Bool, outfit: MuseScore.Outfit, coverReader: ((FaceExpression?) -> FaceCover?)?,
            document: MuseScore.DocumentRead?) {
        let headRect = MuseScore.headBox(face.boundingBox).pixels(in: image).integral
        let headCrop = image.cropping(to: headRect)

        var labels: [String: Float] = [:]
        var expression: FaceExpression?
        let expressionGroup = DispatchGroup()
        var expressionResult: FaceExpression?
        var expressionMs = 0.0
        // What covers the face (see `FaceCover`), selfies only. A closure, so the costly
        // read runs only if no cheaper gate has dropped the photo; it takes the
        // expression read on the same crop for the face's geometry.
        var coverReader: ((FaceExpression?) -> FaceCover?)?
        if readCover, let headCrop {
            let faceRect = face.boundingBox.pixels(in: image)
                .offsetBy(dx: -headRect.minX, dy: -headRect.minY)
            coverReader = { [self] expression in
                timed("score.cover") { FaceCover.read(headCrop: headCrop, face: faceRect, landmarks: expression?.landmarks) }
            }
        }
        // Glasses, hat and face-cover labels on the head crop.
        if let headCrop {
            let classify = VNClassifyImageRequest()
            timed("score.labels") { try? VNImageRequestHandler(cgImage: headCrop, orientation: .up, options: [:]).perform([classify]) }
            for result in classify.results ?? [] where result.confidence >= 0.1 {
                let name = result.identifier
                if name == "sunglasses" || name == "eyeglasses" || MuseScore.hatLabels.contains(name) || MuseScore.coverLabels.contains(name) { labels[name] = result.confidence }
            }
            // MediaPipe on the CPU while Vision takes the Neural Engine: the two
            // overlap instead of queueing.
            expressionGroup.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                let started = Date()
                expressionResult = FaceExpression.read(headCrop: headCrop)
                expressionMs = Date().timeIntervalSince(started) * 1000
                expressionGroup.leave()
            }
        }

        // Hands anywhere in the render; one with most of its points on the face
        // is over it. Skin-coloured, so no colour check would see it.
        let hands = VNDetectHumanHandPoseRequest()
        hands.maximumHandCount = 2
        var zone = face.boundingBox.insetBy(dx: -face.boundingBox.width * 0.15, dy: -face.boundingBox.height * 0.15)
        timed("score.hands") {
            if let (crop, zoneInCrop) = FaceRecognizer.crop(image, around: zone,
                                                                                  scale: Self.handsNearCropScale) {
                try? VNImageRequestHandler(cgImage: crop, orientation: .up, options: [:]).perform([hands])
                zone = zoneInCrop
            } else {
                try? handler.perform([hands])
            }
        }
        /// Whether a hand has at least `handPointsOnFace` confident points inside `area`.
        func handIn(_ area: CGRect) -> Bool {
            (hands.results ?? []).contains { hand in
                guard let points = try? hand.recognizedPoints(.all) else { return false }
                return points.values.filter { $0.confidence > 0.3 && area.contains($0.location) }.count >= MuseScore.handPointsOnFace
            }
        }
        let handOnFace = handIn(zone)
        // The same count over the wider area.
        let grow = Self.handNearFaceScale - 1
        let nearZone = zone.insetBy(dx: -zone.width * grow / 2, dy: -zone.height * grow / 2)
        let handNearFace = handIn(nearZone)

        // The outfit (see `MuseScore.outfitMultiplier`): formal-wear labels over the
        // whole render, busyness from the clothing below the face.
        let whole = VNClassifyImageRequest()
        timed("score.outfit") { try? handler.perform([whole]) }
        var dressy: Float = 0
        for result in whole.results ?? [] where MuseScore.dressyLabels.contains(result.identifier) && result.confidence > dressy {
            dressy = result.confidence
        }
        let box = face.boundingBox
        let torso = CGRect(x: box.midX - box.width * 1.5, y: box.minY - box.height * 3, width: box.width * 3, height: box.height * 2.8)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        let torsoRect = torso.pixels(in: image).integral
        var busy: Float = 0
        if torsoRect.width > 8, torsoRect.height > 8, let torsoCrop = image.cropping(to: torsoRect) {
            busy = timed("score.busy") { MuseScore.busyness(of: torsoCrop) }
        }
        // Document facts: the whole-photo labels from above and Vision's document segmentation.
        let docLabels = (whole.results ?? []).filter { Self.documentLabels.contains($0.identifier) && $0.confidence >= 0.01 }
            .map { (label: $0.identifier, confidence: $0.confidence) }
        let page = VNDetectDocumentSegmentationRequest()
        timed("score.text") { try? handler.perform([page]) }
        let found = page.results?.first
        let pageBox = found?.boundingBox ?? .zero
        let document = MuseScore.DocumentRead(docConfidence: found?.confidence ?? 0,
                                              docArea: Float(pageBox.width * pageBox.height),
                                              faceInDoc: pageBox.contains(CGPoint(x: face.boundingBox.midX, y: face.boundingBox.midY)),
                                              docLabels: docLabels)
        // Join the expression read started above.
        expressionGroup.wait()
        expression = expressionResult
        stageMs["score.expression", default: 0] += expressionMs
        var outfit = MuseScore.Outfit(dressy: dressy, busy: busy)
        let capLabels = Set(Self.garmentCaps.flatMap { $0.labels }).union(Self.looseGarmentLabels)
        outfit.garments = (whole.results ?? []).filter { capLabels.contains($0.identifier) && $0.confidence > 0.1 }
            .map { (label: $0.identifier, confidence: $0.confidence) }
        return (expression, labels, handOnFace, handNearFace, outfit, coverReader, document)
    }

    /// Whether a photo is of the shopper, run through every gate, and its score if so.
    func matchPerson(in image: UIImage, asset: PHAsset) -> PhotoOutcome {
        // Cleared first, so a photo that leaves early (no face, a group) does not
        // carry the previous photo's state.
        lastBodyRetry = nil
        lastEarlyNoMatch = false
        lastEmbeddings = []
        lastScanFaceRetry = nil
        lastCropBox = nil
        lastTrace = [:]
        // The crop of a group photo runs through here too (`groupCropScale` set).
        let onCrop = groupCropScale != nil
        if !onCrop { lastGroupCropped = false }
        guard let reference = referenceEmbedding, let recognizer = Self.faceRecognizer,
              let cgImage = image.cgImage else { lastTrace["why"] = "no reference or image"; return .noFace }
        lastTrace["render"] = "\(cgImage.width)x\(cgImage.height)"
        lastTrace["orientation"] = "\(image.imageOrientation.rawValue)"

        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: Self.cgOrientation(image.imageOrientation),
            options: [:]
        )
        timed("detect") { try? handler.perform([request]) }

        var allFaces = request.results ?? []
        // No face on the render: one more look at the head alone, placed by the body
        // pose. The face it finds reads from its own
        // enlarged crop (`embed` below) and clears the size floor on the copy it was cut from.
        var retry: HeadCropFace?
        var retrySourceWidth: CGFloat = 0
        if allFaces.isEmpty,
           let found = timed("faceRetry", { scanHeadCropFace(in: cgImage, orientation: Self.cgOrientation(image.imageOrientation), asset: asset) }) {
            retry = found.face
            retrySourceWidth = found.sourceWidth
            allFaces = [found.face.face]
            let px = Int(found.face.face.boundingBox.width * found.sourceWidth)
            lastTrace["headCropFace"] = px
            print("🔁 scan — no face on the render, found one on the head crop, \(px) px wide")
        }
        guard !allFaces.isEmpty else {
            lastTrace["why"] = lastScanFaceRetry == nil ? "Vision found no face" : "Vision found no face, none on the head crop either"
            return .noFace
        }
        lastTrace["facesFound"] = allFaces.count

        // Faces too small beside the largest are bystanders (see `bystanderRatio`):
        // they neither reject the photo nor get a turn at matching.
        let mainFaceWidth = allFaces.map(\.boundingBox.width).max() ?? 0
        // Largest first: the body check and the type read the first face, and with
        // several faces of the shopper the largest is the one the photo is of.
        let faces = allFaces.filter { $0.boundingBox.width >= mainFaceWidth * Self.bystanderRatio }
            .sorted { $0.boundingBox.width > $1.boundingBox.width }

        lastTrace["facesUsed"] = faces.count
        // A larger render of the same photo, loaded at most once and only if asked
        // for. Network off, so nil when no larger copy is on the phone.
        var largerLoaded = false
        var largerCache: CGImage?
        func largerRender() -> CGImage? {
            // A crop has no larger copy: its pixels are the render's.
            if onCrop { return nil }
            if !largerLoaded {
                largerLoaded = true
                // `loadPhotoResult`, not `loadPhoto`: the latter would overwrite
                // `lastLoadFromCloud`, which the fetch below reads.
                let largerLoad = loadPhotoResult(asset: asset, pixels: Self.fullResPixels)
                largerCache = largerLoad.image?.cgImage
                    .flatMap { $0.width > cgImage.width ? $0 : nil }
                // A photo that came from iCloud has no bigger copy on the phone. Fetch
                // one just large enough for the face floor, not the full original.
                // The same when the scan render came from the phone's reduced copy and the
                // original is in iCloud: with "Optimise iPhone Storage" that copy answers the
                // scan render without the iCloud flag, and nothing bigger is on the phone.
                // Not past the iCloud pass's limit — see `cloudHardStop`.
                let phoneCopyInCloud = Self.cloudLargerForPhoneCopy && !lastLoadFromCloud
                    && (largerLoad.inCloud || largerLoad.localCopy || largerLoad.thumbnail != nil)
                let fetchBigger = lastLoadFromCloud || phoneCopyInCloud
                let pastLimit = Self.cloudHardStop && (cloudLargerDeadline.map { Date() > $0 } ?? false)
                if pastLimit, largerCache == nil, fetchBigger { cloudLargerSkipped += 1 }
                if largerCache == nil, fetchBigger, Self.cloudDownloadsAllowed, !pastLimit {
                    if phoneCopyInCloud { lastTrace["largerFrom"] = "iCloud: the scan render was the phone's reduced copy" }
                    let ratio = faces.map(\.boundingBox.width).max() ?? 0
                    // The box is a share of the width; the size asked for is the long side — see `largerCopyBySide`.
                    let side = Self.largerCopyBySide ? CGFloat(max(cgImage.width, cgImage.height)) / CGFloat(max(cgImage.width, 1)) : 1
                    let needed = min(Self.fullResPixels, max(Self.loadPixels * 1.5, Self.minFacePixels / max(ratio, 0.01) * side * 1.25))
                    let fetched = loadFromCloudResult(asset: asset, pixels: needed, timeout: Self.cloudTimeoutNow)
                    largerCache = fetched.image?.cgImage.flatMap { $0.width > cgImage.width ? $0 : nil }
                    if largerCache != nil {
                        cloudLargerDownloads += 1
                        if phoneCopyInCloud { cloudLargerPhoneCopy += 1 }
                    }
                }
            }
            return largerCache
        }

        // Several faces are a group unless every one is the shopper, a mirror shot.
        lastShopperFaces = 1
        if faces.count > 1 {
            // Past `sameShopperFacesMax` the photo is a group; with the crop on it still gets one
            // try when exactly one of up to `groupCropMaxFaces` faces is the shopper's.
            let cropTry = !onCrop && faces.count <= Self.groupCropMaxFaces
            guard faces.count <= Self.sameShopperFacesMax || cropTry else { return .group(faceCount: faces.count) }
            // Without a store the first miss ends the loop. With one, every face's vector
            // is kept, so the next scan can re-judge the group without loading the photo.
            // The crop needs every face too, to be sure only one is the shopper's.
            var vectors: [[Float]] = []
            var distances: [Float] = []
            var allMatch = true
            for face in faces {
                guard let candidate = timed("group", { recognizer.embedding(in: cgImage, near: face.boundingBox, seed: face) }) else {
                    allMatch = false
                    break
                }
                vectors.append(candidate)
                let distance = FaceRecognizer.distance(reference, candidate)
                distances.append(distance)
                if distance >= Self.matchThreshold {
                    allMatch = false
                    if scanStore == nil && !cropTry { break }
                }
            }
            lastEmbeddings = vectors.count == faces.count ? vectors : []
            if allMatch && faces.count <= Self.sameShopperFacesMax {
                lastShopperFaces = faces.count
            } else {
                lastTrace["groupDistances"] = distances.map { (Double($0) * 1000).rounded() / 1000 }
                guard cropTry, vectors.count == faces.count, let shopper = Self.shopperFace(distances),
                      let outcome = groupCrop(image: image, cgImage: cgImage, faces: faces, shopper: shopper, asset: asset, larger: largerRender)
                else { return .group(faceCount: faces.count) }
                return outcome
            }
        }

        // The widest face in pixels of the loaded render (Vision's boxes are normalised).
        let widest = faces.map { $0.boundingBox.width * CGFloat(cgImage.width) }.max() ?? 0
        lastTrace["facePx"] = Int(widest)
        lastTrace["faceYawRad"] = (faces.first?.yaw.map { ($0.doubleValue * 100).rounded() / 100 } as Any?) ?? NSNull()
        lastTrace["faceBoxCentre"] = (faces.first.map { [($0.boundingBox.midX * 100).rounded() / 100, ($0.boundingBox.midY * 100).rounded() / 100] } as Any?) ?? NSNull()


        // Face-size floor. The larger render is loaded only when the original is big
        // enough to clear it, so a photo small in every copy costs nothing extra.
        let widestRatio = faces.map(\.boundingBox.width).max() ?? 0
        if widest < Self.minFacePixels {
            lastTrace["faceFloor"] = "\(Int(widest))px at the scan render, under \(Int(Self.minFacePixels))"
            if retry != nil {
                // The head crop was cut from the largest copy on the phone already. Under the floor
                // there, with an original that clears it, the larger copy comes from iCloud and the
                // head is cut again from that — see `headCropLargerFromCloud`.
                if Self.headCropLargerFromCloud, widestRatio * retrySourceWidth < Self.minFacePixels,
                   widestRatio * CGFloat(asset.pixelWidth) >= Self.minFacePixels,
                   let larger = largerRender(), let pose = lastBodyObservation,
                   let upright = BodyScore.upright(larger, .up),
                   let found = headCropFace(in: upright, pose: pose) {
                    retry = found
                    retrySourceWidth = CGFloat(upright.width)
                    lastTrace["headCropFaceLarger"] = Int(found.face.boundingBox.width * retrySourceWidth)
                }
                let retryRatio = retry?.face.boundingBox.width ?? widestRatio
                guard retryRatio * retrySourceWidth >= Self.minFacePixels else { return .faceTooSmall(pixels: Int(widest)) }
            } else {
                guard widestRatio * CGFloat(asset.pixelWidth) >= Self.minFacePixels else { return .faceTooSmall(pixels: Int(widest)) }
                guard let larger = largerRender(), widestRatio * CGFloat(larger.width) >= Self.minFacePixels
                else { return .faceTooSmall(pixels: Int(widest)) }
            }
        }

        // Distances of every face in `source` to the selfie; nil when none could be
        // embedded. Defined here so the full-body gate can ask first.
        func score(from source: CGImage) -> [Float]? {
            timed("embed") { embed(from: source) }
        }
        func embed(from source: CGImage) -> [Float]? {
            var distances: [Float] = []
            var vectors: [[Float]] = []
            for face in faces {
                // Vision's boxes are normalised, so they fit the larger render unchanged.
                // Seeded with the observation when `source` is the render it was detected on.
                // A face from the head crop reads on that enlarged crop, whichever render is asked for.
                guard let candidate = retry.flatMap({ recognizer.embedding(in: $0.crop, near: $0.cropFace.boundingBox, seed: $0.cropFace) })
                        ?? recognizer.embedding(in: source, near: face.boundingBox, seed: source === cgImage ? face : nil) else { continue }
                vectors.append(candidate)
                let distance = FaceRecognizer.distance(reference, candidate)
                distances.append(distance)
            }
            guard !distances.isEmpty else { return nil }
            // For the store: only a complete set, so a stored group verdict never
            // rests on a face that was skipped here.
            lastEmbeddings = vectors.count == faces.count ? vectors : []
            return distances
        }

        // Match before pose: a face clearly not the shopper's returns here with an
        // empty body. It never reaches the grid either way.
        var quick: [Float]? = score(from: cgImage)
        if let quick {
            let best = quick.min() ?? 1
            lastTrace["distanceQuick"] = (Double(best) * 1000).rounded() / 1000
            if best >= Self.gapCutCeiling && (widest >= Self.fullResFaceBelow || best >= Self.earlyNoMatchSmallFace) {
                lastEarlyNoMatch = true
                let unchecked = BodyCheck.unseen(people: 1)
                let ratio = Self.faceRatio(boxWidth: faces.map(\.boundingBox.width).max() ?? 0, in: cgImage)
                lastEyeSpacing = nil
                lastTrace["why"] = "face too far from the selfie before pose (at or over \(Self.gapCutCeiling))"
                return .scored(distances: quick, body: unchecked,
                               type: Self.photoType(faceRatio: ratio, yaw: faces.first?.yaw?.doubleValue, body: unchecked),
                               museScore: nil)
            }
        }

        // Pose runs after the face gates on purpose: it is the most expensive request,
        // so it only runs on photos that already have one usable face.
        var body = timed("pose") { bodyCheck(in: cgImage, orientation: Self.cgOrientation(image.imageOrientation),
                                             face: faces.first?.boundingBox) }
        // Each reflection of the shopper has a body too; those are not other people.
        body.shopperFaces = lastShopperFaces
        lastTrace["body"] = Self.bodyTrace(body)
        // What the body score reads: the render the kept body was found on.
        var bodyObservation = lastBodyObservation
        var bodyImage = cgImage
        var bodyOrientation = Self.cgOrientation(image.imageOrientation)

        // Only the shopper in the photo. The person detector also finds someone with
        // their back to the camera, whom the face gate cannot see.
        // A painted-out silhouette on the crop can still be counted as a person, so the crop skips this.
        if body.hasOthers && !onCrop {
            // One matched face among people the face gate cannot see: the crop route.
            if lastShopperFaces == 1 {
                quick = quick ?? score(from: cgImage)
                if let distances = quick, let best = distances.min(), best < Self.matchThreshold,
                   let shopper = distances.firstIndex(of: best),
                   let outcome = groupCrop(image: image, cgImage: cgImage, faces: faces, shopper: shopper, asset: asset, larger: largerRender) { return outcome }
            }
            lastTrace["why"] = "person detector counted \(body.people) people, \(lastShopperFaces) of them the shopper's face"
            return .otherPeople(body: body)
        }
        if onCrop && body.hasOthers { lastTrace["peopleOnCrop"] = body.people }
        // An animal beside the shopper, read like a second person.
        if let upright = BodyScore.upright(cgImage, Self.cgOrientation(image.imageOrientation)),
           let animal = BodyObjects.animalBeside(timed("score.objects") { BodyObjects.readAll(upright: upright) }, ratio: Self.animalBesideRatio) {
            lastTrace["why"] = "\(animal.label) \(twoPlaces(animal.confidence)) beside the shopper"
            return .animal(label: animal.label, body: body)
        }

        let faceRatio = Self.faceRatio(boxWidth: faces.map(\.boundingBox.width).max() ?? 0, in: cgImage)
        // Eye spacing of the widest face, for the selfie rule. Skipped when a lower-body
        // joint is in frame, since such a photo is never a selfie.
        let widestFace = faces.max { $0.boundingBox.width < $1.boundingBox.width }
        // Measured on the scan's render, then scaled to the original's pixels. A crop keeps the render's scale.
        let originalScale = groupCropScale ?? CGFloat(max(asset.pixelWidth, asset.pixelHeight)) / CGFloat(max(cgImage.width, cgImage.height))
        let eyeSpacing = body.lowerJoints == 0
            ? timed("type.eyes") { Self.eyeSpacing(of: widestFace, in: cgImage, handler: handler) }.map { $0 * originalScale }
            : nil
        lastEyeSpacing = eyeSpacing
        lastTrace["faceRatio"] = (Double(faceRatio) * 1000).rounded() / 1000
        lastTrace["eyeSpacingPx"] = (eyeSpacing.map { Int($0) } as Any?) ?? NSNull()
        // A selfie has no lower body, so it skips the full-body gate. The same rule
        // as `photoType`, read before the body retry.
        let isSelfie = Self.photoType(faceRatio: faceRatio, eyeSpacing: eyeSpacing, yaw: nil, body: body) == .selfie
        // A face cut from a group is not a selfie: the crop must hold the body.
        if onCrop && isSelfie { lastTrace["why"] = "the crop reads as a selfie (no lower joints)"; return .notFullBody(body: body) }
        if !isSelfie && !body.isHeadToToe {
            // Legs seen but not enough of them: one more look at the larger render,
            // only when the face already matches, so strangers cost nothing extra.
            guard body.headSeen, body.lowerJoints >= 1,
                  let quick = quick ?? score(from: cgImage), (quick.min() ?? 1) < Self.matchThreshold,
                  let larger = largerRender()
            else {
                lastTrace["why"] = "head seen \(body.headSeen), lower joints \(body.lowerJoints), no retry (face distance over the cut or no larger render)"
                return .notFullBody(body: body)
            }
            var again = timed("pose") { bodyCheck(in: larger, orientation: .up, face: faces.first?.boundingBox) }
            again.shopperFaces = lastShopperFaces
            lastBodyRetry = again.isHeadToToe
            lastTrace["bodyRetry"] = Self.bodyTrace(again)
            if again.hasOthers { lastTrace["why"] = "larger render counted \(again.people) people"; return .otherPeople(body: again) }
            guard again.isHeadToToe else { lastTrace["why"] = "not head to toe even on the larger render"; return .notFullBody(body: body) }
            body = again
            bodyObservation = lastBodyObservation
            bodyImage = larger
            bodyOrientation = .up
        }

        // The photo's type, from inputs already in hand.
        let yaw = faces.first?.yaw?.doubleValue
        let type = Self.photoType(faceRatio: faceRatio, eyeSpacing: eyeSpacing, yaw: yaw, body: body)
        lastTrace["typeBy"] = type == .selfie ? "no lower joints and face big enough"
            : body.shoulderSpread != nil ? "shoulder spread \((Double(body.shoulderSpread!) * 1000).rounded() / 1000) (side under \(Self.sideShoulderSpread), three-quarter under \(Self.threeQuarterShoulderSpread))"
            : "head yaw fallback (no shoulder spread)"

        // A small face is re-embedded from the larger render. Only photos past every
        // gate get here; the face box is normalised, so it fits.
        let matchedSoFar = ((quick ?? score(from: cgImage))?.min() ?? 1) < Self.matchThreshold
        var source = cgImage
        // A downloaded photo fetches its bigger copy only once the face has matched.
        if widest < Self.fullResFaceBelow, !lastLoadFromCloud || matchedSoFar || largerCache != nil, let larger = largerRender() {
            source = larger
        }
        guard let scored = (source === cgImage ? quick : nil) ?? score(from: source) else { return .noFace }
        // Matches only — the rest never reach the grid, so their score is never
        // read. On the scan's render and its handler, not the larger crop.
        var museScore: MuseScore?
        // A side just past the cut is scored too, for the session rescue at the end of the scan — see `sessionRescueEnabled`.
        let bestNow = scored.min() ?? 1
        if bestNow < Self.matchThreshold || (Self.sessionRescueEnabled && type == .side && bestNow < Self.sessionRescueMaxDistance) {
            museScore = timed("score") {
                let context = museContext(face: faces[0], in: cgImage, handler: handler, readCover: type == .selfie)
                // The selfie gates' inputs. Camera data is read
                // from the original on the phone.
                var gates: MuseScore.SelfieGates?
                if type == .selfie {
                    let camera = timed("score.camera") { Original.camera(for: asset) }
                    gates = MuseScore.SelfieGates(eyeSpacingOriginal: eyeSpacing.map { Float($0) },
                                                  originalScale: Float(originalScale),
                                                  originalLongSide: Float(max(asset.pixelWidth, asset.pixelHeight)),
                                                  camera: camera)
                }
                // The full-length body score.
                var bodyScore: BodyScore?
                if type != .selfie, let bodyObservation {
                    var objects: [BodyObjects.Object] = []
                    if let upright = BodyScore.upright(bodyImage, bodyOrientation) {
                        objects = timed("score.objects") { BodyObjects.read(upright: upright) }
                    }
                    bodyScore = timed("score.body") { BodyScore(image: bodyImage, orientation: bodyOrientation, body: bodyObservation,
                                                               face: faces[0].boundingBox, originalScale: Double(originalScale) * Double(cgImage.width) / Double(bodyImage.width),
                                                               caps: Self.garmentCaps(for: context.outfit), objects: objects) }
                }
                return timed("score.terms") { MuseScore(face: faces[0], in: cgImage, handler: handler, faceWidth: widest,
                                                         expression: context.expression, labels: context.labels, handOnFace: context.handOnFace,
                                                         handNearFace: context.handNearFace,
                                                         outfit: context.outfit, selfie: type == .selfie, gates: gates, coverReader: context.coverReader,
                                                         document: context.document, body: bodyScore) }
            }
        }
        // Where the photo is shown and sent from.
        lastCropBox = cropBox(type: type)
        if let crop = lastCropBox { lastTrace["crop"] = Self.cropTrace(crop) }
        return .scored(distances: scored, body: body, type: type, museScore: museScore)
    }

    /// Which face the crop takes as the shopper's, from each face's distance to the selfie: the one face under
    /// the cut, or the closest when the next is `groupCropClosestGap` or more behind it. Nil otherwise.
    static func shopperFace(_ distances: [Float]) -> Int? {
        let order = distances.indices.sorted { distances[$0] < distances[$1] }
        guard let best = order.first, distances[best] < matchThreshold else { return nil }
        if order.count == 1 || distances[order[1]] >= matchThreshold { return best }
        return distances[order[1]] - distances[best] >= groupCropClosestGap ? best : nil
    }

    /// The crop route for a photo with other people in it. The shopper's crop
    /// (`GroupCrop.shopper`) is put through `matchPerson` again as a photo of one person, with the render's
    /// pixel scale, no larger render and no further crop. Returns that outcome when the crop was scored;
    /// nil when no crop could be made or the crop failed a gate, with the reason under
    /// `lastTrace["groupCrop"]`, so the caller leaves the photo out as before.
    func groupCrop(image: UIImage, cgImage: CGImage, faces: [VNFaceObservation], shopper: Int, asset: PHAsset,
                   larger: () -> CGImage?) -> PhotoOutcome? {
        var trace: [String: Any] = ["faces": faces.count, "shopperFace": shopper]
        defer { lastTrace["groupCrop"] = trace }
        guard let base = BodyScore.upright(cgImage, Self.cgOrientation(image.imageOrientation)) else { trace["why"] = "no upright render"; return nil }
        let faceRatio = faces[shopper].boundingBox.width
        let baseLong = CGFloat(max(base.width, base.height))
        // The larger copy at `times` the scan render's long side (never above its own size), scaled down so the
        // masks stay cheap. Vision's boxes are normalised, so they fit any size.
        var renderTimes: CGFloat = 1
        func largerRender(times: CGFloat) -> CGImage? {
            guard let big = larger() else { return nil }
            let bigLong = CGFloat(max(big.width, big.height))
            let wanted = min(bigLong, max(baseLong * times, Self.minFacePixels / max(faceRatio, 0.01) * 1.25))
            guard let render = Double(wanted / bigLong) < 0.98 ? BodyScore.resampled(big, by: Double(wanted / bigLong)) : big else { return nil }
            renderTimes = CGFloat(max(render.width, render.height)) / baseLong
            return render
        }
        // The crop keeps the render's pixels, so a face under the floor is cut from the larger copy instead.
        var upright = base
        if faceRatio * CGFloat(base.width) < Self.minFacePixels, let render = largerRender(times: 1.5) {
            upright = render
            trace["render"] = "\(upright.width)x\(upright.height) from the larger copy"
        }
        // The outer photo's state, back in place when the crop fails, so the store and the trace see the full photo.
        let outer = (trace: lastTrace, embeddings: lastEmbeddings, shopperFaces: lastShopperFaces, earlyNoMatch: lastEarlyNoMatch)
        // The shopper's crop from `render`, through `matchPerson` as a photo of one person. Nil when no crop could be made.
        // The crop's place in the render, as the photo's crop box when the crop is scored.
        var cropBox: CGRect?
        func scoreCrop(_ render: CGImage) -> PhotoOutcome? {
            guard let crop = timed("groupCrop", { GroupCrop.shopper(in: render, face: faces[shopper].boundingBox,
                                                                    faces: faces.map(\.boundingBox), trace: &trace) }) else { return nil }
            groupCropScale = CGFloat(max(asset.pixelWidth, asset.pixelHeight)) / CGFloat(max(render.width, render.height))
            // Edge: the photo cut on the one side the others stand — see `uploadCropEdge`; the whole photo
            // when nobody's body is beside. Tight: the joint box with the upload margins, not the 3:4 scoring
            // crop — see `uploadCropTight`.
            let full = CGRect(x: 0, y: 0, width: render.width, height: render.height)
            if Self.uploadCropEdge, let edge = crop.edge {
                cropBox = edge == full ? nil : CGRect(x: edge.minX / full.width, y: edge.minY / full.height,
                                                     width: edge.width / full.width, height: edge.height / full.height)
                let outcome = matchPerson(in: UIImage(cgImage: crop.image), asset: asset)
                groupCropScale = nil
                return outcome
            }
            var shown = Self.uploadCropTight
                ? CGRect(x: crop.framed.minX - crop.framed.width * Self.uploadCropSideMargin,
                         y: crop.framed.minY - crop.framed.height * Self.uploadCropHeadRoom,
                         width: crop.framed.width * (1 + 2 * Self.uploadCropSideMargin),
                         height: crop.framed.height * (1 + Self.uploadCropHeadRoom + Self.uploadCropFootRoom))
                    .intersection(CGRect(x: 0, y: 0, width: render.width, height: render.height))
                : crop.box
            // Checked, not trusted — see `GroupCrop.holdsShopper`: a box without the face and joints sends the whole photo.
            if !GroupCrop.holdsShopper(shown, framed: crop.framed) { trace["uploadCropRefused"] = "face or joints outside the box"; shown = full }
            cropBox = shown == full ? nil : CGRect(x: shown.minX / CGFloat(render.width), y: shown.minY / CGFloat(render.height),
                             width: shown.width / CGFloat(render.width), height: shown.height / CGFloat(render.height))
            let outcome = matchPerson(in: UIImage(cgImage: crop.image), asset: asset)
            groupCropScale = nil
            return outcome
        }
        guard var outcome = scoreCrop(upright) else { return nil }
        // Legs seen but no ankle: one more crop from the larger copy, as the whole-photo retry.
        if case .notFullBody(let body) = outcome, body.headSeen, body.lowerJoints >= 1, renderTimes < Self.groupCropRetryTimes,
           let render = largerRender(times: Self.groupCropRetryTimes) {
            trace["firstTry"] = lastTrace
            trace["retryRender"] = "\(render.width)x\(render.height)"
            if let again = scoreCrop(render) { outcome = again }
        }
        if case .scored = outcome {
            // Shown and sent as the crop itself, not a box read on the crop.
            lastCropBox = cropBox
            if let crop = lastCropBox {
                lastTrace["crop"] = Self.cropTrace(crop)
                print("  \u{2702}\u{fe0f} crop kept for the page and the upload — \(Int(crop.width * 100))% of the width, \(Int(crop.height * 100))% of the height")
            }
            // The crop's own trace stands, marked as the crop's.
            lastGroupCropped = true
            lastTrace["groupCropped"] = true
            return outcome
        }
        trace["onCrop"] = lastTrace
        let gate: String = {
            switch outcome {
            case .noFace: return "no face on the crop"
            case .group(let n): return "\(n) faces on the crop"
            case .faceTooSmall(let px): return "face \(px)px on the crop, under \(Int(Self.minFacePixels))"
            case .otherPeople(let body): return "\(body.people) people on the crop"
            case .animal(let label, _): return "\(label) beside the shopper on the crop"
            case .notFullBody(let body): return "not head to toe on the crop (head \(body.headSeen), lower joints \(body.lowerJoints), ankles \(body.ankles))"
            case .scored: return "scored"
            }
        }()
        trace["why"] = "the crop was left out: \(gate)\(lastTrace["why"].map { " — \($0)" } ?? "")"
        lastTrace = outer.trace
        lastEmbeddings = outer.embeddings
        lastShopperFaces = outer.shopperFaces
        lastEarlyNoMatch = outer.earlyNoMatch
        lastBodyRetry = nil
        return nil
    }

    /// The garment caps a photo's labels call for — see `garmentCaps` — and whether a loose
    /// garment was named (`looseGarmentLabels`). Nil when nothing hit.
    static func garmentCaps(for outfit: MuseScore.Outfit) -> BodyScore.Caps? {
        var caps = BodyScore.Caps()
        if let loose = outfit.garments.filter({ looseGarmentLabels.contains($0.label) && $0.confidence >= looseGarmentLine }).max(by: { $0.confidence < $1.confidence }) {
            caps.loose = String(format: "%@ %.2f", loose.label, loose.confidence)
        }
        for rule in garmentCaps {
            guard let hit = outfit.garments.filter({ rule.labels.contains($0.label) && $0.confidence >= rule.line }).max(by: { $0.confidence < $1.confidence })
            else { continue }
            caps.torso = min(caps.torso, rule.torso); caps.legs = min(caps.legs, rule.legs); caps.arms = min(caps.arms, rule.arms)
            let why = String(format: "%@ %.2f", hit.label, hit.confidence)
            if !caps.why.contains(why) { caps.why.append(why) }
        }
        return caps.why.isEmpty && caps.loose == nil ? nil : caps
    }

    /// A body check as plain numbers, for the scan report's per-photo trail.
    static func bodyTrace(_ body: BodyCheck) -> [String: Any] {
        func r(_ v: CGFloat) -> Double { (Double(v) * 1000).rounded() / 1000 }
        return ["headSeen": body.headSeen, "lowerJoints": body.lowerJoints, "ankles": body.ankles, "span": r(body.span),
                "footRoom": r(body.footRoom), "people": body.people, "headToToe": body.isHeadToToe, "kneeLength": body.isKneeLengthSide,
                "shoulderSpread": (body.shoulderSpread.map(r) as Any?) ?? NSNull(),
                "needs": ["ankles": minAnkles, "knees": gateKnees]]
    }

    // MARK: - Body check

    /// How far outside the face box a body's head points may sit and still make it
    /// that face's body, as a fraction of the box. Generous: the ears sit on the box
    /// edge, and a turned head moves the nose.
    static let bodyFaceMargin: CGFloat = 0.5

    /// What pose detection finds of the body. With `face`, only the body whose head
    /// sits on that face is read, never someone else's legs.
    /// The scan's second look at a photo with no face on the render.
    /// A cheap person read first; then the body pose; then `headCropFace` on the largest copy on the
    /// phone (the render when none is bigger; never iCloud). Sets `lastScanFaceRetry`. Nil when no face
    /// is found. `sourceWidth` is the width of the copy the head was cut from, for the size floor.
    func scanHeadCropFace(in cgImage: CGImage, orientation: CGImagePropertyOrientation,
                          asset: PHAsset) -> (face: HeadCropFace, sourceWidth: CGFloat)? {
        let people = VNDetectHumanRectanglesRequest()
        people.upperBodyOnly = false
        try? VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:]).perform([people])
        guard let tallest = people.results?.map(\.boundingBox.height).max(),
              tallest >= Self.scanFaceRetryPersonHeight else { return nil }
        lastScanFaceRetry = "tried"
        _ = bodyCheck(in: cgImage, orientation: orientation)
        guard let pose = lastBodyObservation else { return nil }
        // `loadPhotoResult`, not `loadPhoto`: the latter would overwrite `lastLoadFromCloud`.
        let larger = loadPhotoResult(asset: asset, pixels: Self.fullResPixels).image
            .flatMap { image in image.cgImage.map { (cg: $0, orientation: Self.cgOrientation(image.imageOrientation)) } }
            .flatMap { $0.cg.width > cgImage.width ? $0 : nil }
        let source = larger ?? (cg: cgImage, orientation: orientation)
        guard let upright = BodyScore.upright(source.cg, source.orientation),
              let found = headCropFace(in: upright, pose: pose) else { return nil }
        lastScanFaceRetry = "found"
        return (found, CGFloat(upright.width))
    }

    /// Where a scored photo is shown and sent from: the shopper's person box from
    /// the scan's own body read, with the crop margins, when someone else is in the frame or the shopper is
    /// under `uploadCropWhenNarrowerThan` of the width. Nil for a selfie, a shopper already wide and alone,
    /// or no box: shown and sent whole. A fraction of the upright photo, origin top-left.
    func cropBox(type: PhotoType) -> CGRect? {
        // Only the group route crops — see `uploadCropGroupOnly`; its box is set in `groupCrop`.
        guard !Self.uploadCropGroupOnly, type != .selfie, let box = lastShopperBox else { return nil }
        guard lastPeopleBoxes.count > 1 || box.width < Self.uploadCropWhenNarrowerThan else { return nil }
        return Self.cropRegion(around: box)
    }

    /// A Vision person box (origin bottom-left) widened by the crop margins and kept inside the frame, as a
    /// fraction of the photo with the origin top-left.
    static func cropRegion(around box: CGRect) -> CGRect {
        let region = CGRect(x: box.minX - box.width * uploadCropSideMargin,
                            y: box.minY - box.height * uploadCropFootRoom,
                            width: box.width * (1 + 2 * uploadCropSideMargin),
                            height: box.height * (1 + uploadCropHeadRoom + uploadCropFootRoom))
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        return CGRect(x: region.minX, y: 1 - region.maxY, width: region.width, height: region.height)
    }

    static func cropTrace(_ crop: CGRect) -> [Double] {
        [crop.minX, crop.minY, crop.width, crop.height].map { (Double($0) * 1000).rounded() / 1000 }
    }

    func bodyCheck(in cgImage: CGImage, orientation: CGImagePropertyOrientation,
                   face: CGRect? = nil) -> BodyCheck {
        let request = VNDetectHumanBodyPoseRequest()
        // Counted in the same pass, so the photo is not decoded twice. Whole bodies,
        // not just upper halves, so someone standing beside the shopper is found.
        let peopleRequest = VNDetectHumanRectanglesRequest()
        peopleRequest.upperBodyOnly = false
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        try? handler.perform([request, peopleRequest])

        // Bodies well under the largest are in the distance — see `bystanderRatio`.
        // Heights, not areas: a person side-on is narrow but no shorter.
        let tallest = peopleRequest.results?.map(\.boundingBox.height).max() ?? 0
        let people = peopleRequest.results?.filter { $0.boundingBox.height >= tallest * Self.bystanderRatio }.count ?? 0
        let nobody = BodyCheck.unseen(people: people)
        lastBodyObservation = nil
        lastPeopleBoxes = peopleRequest.results?.map(\.boundingBox) ?? []
        lastShopperBox = nil
        guard let bodies = request.results, !bodies.isEmpty else { return nobody }

        func seen(_ joints: [VNHumanBodyPoseObservation.JointName],
                  of body: VNHumanBodyPoseObservation,
                  atLeast confidence: Float = Self.bodyJointConfidence) -> [VNRecognizedPoint] {
            joints.compactMap { try? body.recognizedPoint($0) }
                .filter { $0.confidence >= confidence }
        }
        let headJoints: [VNHumanBodyPoseObservation.JointName] = [.nose, .leftEye, .rightEye, .leftEar, .rightEar]

        // Face boxes and joints share Vision's normalised space, so the test is direct.
        var observation = bodies[0]
        if let face {
            let zone = face.insetBy(dx: -face.width * Self.bodyFaceMargin,
                                    dy: -face.height * Self.bodyFaceMargin)
            let onFace = { (body: VNHumanBodyPoseObservation) in
                seen(headJoints, of: body).filter { zone.contains($0.location) }.count
            }
            guard let best = bodies.max(by: { onFace($0) < onFace($1) }), onFace(best) > 0
            else { return nobody }
            observation = best
        }
        lastBodyObservation = observation
        // The person box under the kept body's head (or the face given): the shopper's own, for the crop.
        let headPoint = seen(headJoints, of: observation).first?.location ?? face.map { CGPoint(x: $0.midX, y: $0.midY) }
        lastShopperBox = headPoint.flatMap { point in lastPeopleBoxes.filter { $0.contains(point) }.max { $0.height < $1.height } }
            ?? (lastPeopleBoxes.count == 1 ? lastPeopleBoxes[0] : nil)

        let knees = seen([.leftKnee, .rightKnee], of: observation)
        let ankles = seen([.leftAnkle, .rightAnkle], of: observation)
        // The gate's ankles, at `gateAnkleConfidence`; the lower-joint count keeps the usual line.
        let gateAnkles = seen([.leftAnkle, .rightAnkle], of: observation, atLeast: Self.gateAnkleConfidence)
        let head = seen(headJoints, of: observation)

        // Vision's y runs bottom to top, so the span is the highest head point less
        // the lowest ankle — and zero when either end is missing.
        var span: CGFloat = 0
        if let top = head.map(\.location.y).max(), let bottom = gateAnkles.map(\.location.y).min() {
            span = max(0, top - bottom)
        }

        // The body's own turn: shoulders across the photo, against the torso's
        // length. In pixels, because Vision normalises x and y to different sides.
        let sideways: Set<CGImagePropertyOrientation> = [.left, .right, .leftMirrored, .rightMirrored]
        let w = CGFloat(sideways.contains(orientation) ? cgImage.height : cgImage.width)
        let h = CGFloat(sideways.contains(orientation) ? cgImage.width : cgImage.height)
        func pixel(_ joint: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let p = try? observation.recognizedPoint(joint),
                  p.confidence >= Self.spreadJointConfidence else { return nil }
            return CGPoint(x: p.location.x * w, y: p.location.y * h)
        }
        let torso: CGFloat? = {
            guard let neck = pixel(.neck), let root = pixel(.root) else { return nil }
            let length = hypot(neck.x - root.x, neck.y - root.y)
            return length > 1 ? length : nil
        }()
        func spread(_ a: VNHumanBodyPoseObservation.JointName,
                    _ b: VNHumanBodyPoseObservation.JointName) -> CGFloat? {
            guard let torso, let pa = pixel(a), let pb = pixel(b) else { return nil }
            return abs(pa.x - pb.x) / torso
        }

        let result = BodyCheck(lowerJoints: knees.count + ankles.count,
                               ankles: gateAnkles.count,
                               knees: knees.count,
                               headSeen: !head.isEmpty,
                               span: span,
                               footRoom: gateAnkles.map(\.location.y).min() ?? 0,
                               people: people,
                               shoulderSpread: spread(.leftShoulder, .rightShoulder))
        return result
    }

    // MARK: - Reference selfie

    /// Averages the usable selfie frames' embeddings into one reference, which cancels
    /// one frame's quirks (expression, a small turn, a shadow).
    /// Frames under this face capture quality stay out of the blend.
    static let blendQualityFloor: Float = 0.3

    /// The sharpest selfie frame by Vision's face capture quality. Frames with no face
    /// are out; a tie, or no quality at all, keeps the tapped frame, the last one sent.
    func chooseReference(_ frames: [UIImage]) -> (image: UIImage, index: Int, note: String, quality: Float?, qualities: [Float?]) {
        guard frames.count > 1 else { return (frames[0], 0, "1 frame", nil, [nil]) }

        let qualities: [Float?] = frames.map { image in
            guard let cgImage = image.cgImage else { return nil }
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: Self.cgOrientation(image.imageOrientation), options: [:])
            let request = VNDetectFaceRectanglesRequest()
            try? handler.perform([request])
            guard let face = request.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else { return nil }
            let quality = VNDetectFaceCaptureQualityRequest()
            quality.inputFaceObservations = [face]
            try? handler.perform([quality])
            return quality.results?.first?.faceCaptureQuality
        }

        var best = frames.count - 1
        for (index, quality) in qualities.enumerated() {
            guard let quality = quality else { continue }
            if let current = qualities[best], current >= quality { continue }
            best = index
        }
        // Three decimals: frames a second apart often tie at two, and the line
        // should show why one won.
        let scores = qualities.map { $0.map { String(format: "%.3f", $0) } ?? "no face" }.joined(separator: " / ")
        return (frames[best], best, "\(frames.count) frames, quality \(scores) → frame \(best + 1)\(best == frames.count - 1 ? " (tapped)" : "")", qualities[best], qualities)
    }

    // MARK: - Orientation

    /// Vision needs the EXIF orientation — without it a portrait photo is analysed
    /// sideways and no face is found.
    static func cgOrientation(_ orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
