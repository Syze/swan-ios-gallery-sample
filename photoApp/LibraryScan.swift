// Swan Gallery Pick — one library scan: the local pass, the iCloud pass, the end-of-scan gates and the results.

import UIKit
import Photos
import Vision

/// One run of the library scan and its counts. Built and run on the scan queue;
/// messages to the page go out on the main queue.
final class LibraryScan {
    /// Score and type per match.
    typealias MatchScore = (distance: Float, type: PhotoType, score: Float?, breakdown: [String: Any]?)

    /// Held weakly: the scan must not keep the controller alive.
    private weak var controller: ViewController?
    private let assets: [PHAsset]
    private let total: Int
    private let monthsBack: Int
    private let generation: Int
    private let store: ScanStore?
    private let startedAt: Date

    private var matchedIds: [String] = []
    private var matchScores: [String: MatchScore] = [:]
    // Each shown selfie's score, for the gaze resting point.
    private var selfieScores: [String: MuseScore] = [:]
    // Each shown selfie's face detail, for the relative blur gate.
    private var selfieDetail: [String: Float] = [:]
    // Every clean distance scored, match or not, for the gap rule.
    private var scoredDistances: [Float] = []
    // Matches from `gapCutFloor` up to the cut-off: held back until the gap rule
    // has run, then sent last so nothing on screen moves.
    private var heldIds: [String] = []
    // Faces under `gapCutCeiling` with their vectors, for the own-photo keep.
    private var nearFaces: [(id: String, distance: Float, vector: [Float])] = []
    // Near-duplicates — see `duplicateDistance`. Each match's group is its own id
    // or the earlier match it repeats; the page pre-selects one per group.
    private var featurePrints: [(id: String, print: VNFeaturePrintObservation)] = []
    private var dupGroups: [String: String] = [:]
    private var duplicates = 0
    private var lastReport = Date.distantPast

    // Per-gate counts, for the summary.
    private var noImage = 0
    // Scanned from the phone's smaller copy, the full photo being in iCloud.
    private var localCopies = 0
    private var noFace = 0
    private var noMatch = 0
    // How close the rejected faces came: the smallest no-match distance and
    // how many fell within 0.1 of the cut-off.
    private var closestNoMatch: Float?
    private var nearMisses = 0
    /// Sides just past the cut with a full score, for the session rescue — see `sessionRescueEnabled`.
    private struct RescueCandidate { let asset: PHAsset; let distance: Float; let type: PhotoType; let body: BodyCheck; let museScore: MuseScore; let crop: CGRect?; let vector: [Float]? }
    private var rescueCandidates: [RescueCandidate] = []
    private var sessionRescued = 0
    private var matchedFaceRescued = 0
    private var groupSkipped = 0
    // Scored from the shopper's crop.
    private var groupRescued = 0
    private var tooSmall = 0
    private var notFullBody = 0
    private var otherPeople = 0
    // An animal beside the shopper.
    private var animals = 0
    private var sensitiveSkipped = 0
    // Originals sized after a match — see `checkOriginal`.
    private var tooLargeSkipped = 0
    private var noOriginal = 0
    private var sizedByPixels = 0
    // Matches lowered by `MuseScore.tiltMultiplier` (head pitched or turned).
    private var tiltedMatches = 0

    // What the matches cover, for the summary only; the web layer derives
    // coverage from the selection.
    private var found: [PhotoType: Int] = [:]
    private var examined = 0

    // iCloud-only photos whose thumbnail looks like a selfie or a full-length shot.
    private var cloudCandidates = 0
    // Full-size iCloud downloads in flight; thread-safe.
    final class CloudGauge { private let lock = NSLock(); private var n = 0
        func add(_ d: Int) { lock.lock(); n += d; lock.unlock() }
        func set(_ v: Int) { lock.lock(); n = v; lock.unlock() }
        /// Sets only the first time; true then.
        func setOnce(_ v: Int) -> Bool { lock.lock(); defer { lock.unlock() }; if n != 0 { return false }; n = v; return true }
        var value: Int { lock.lock(); defer { lock.unlock() }; return n } }
    private let cloudFullInFlight = CloudGauge()
    /// Bytes of downloaded photos parked until the iCloud pass reads them, and the most at once.
    private let cloudParkedBytes = CloudGauge()
    private var cloudParkedPeakMB = 0
    private var memoryWarnings = 0
    private var memoryWarningObserver: NSObjectProtocol?
    // One download started during the local pass. Its result lands in the job on the
    // download queue; the iCloud pass reads the jobs in order.
    final class CloudJob { let asset: PHAsset; let n: Int; let group = DispatchGroup(); let box = ViewController.LoadBox(); var previewRejected = false; var slowSkipped = false; var frontSkipped = false; var look: String?; var pixels: CGFloat = 0; var previewNote = ""; var data: Data?
        init(asset: PHAsset, n: Int) { self.asset = asset; self.n = n } }
    private var cloudJobs: [CloudJob] = []
    private var cloudSelfieCandidates = 0, cloudFullCandidates = 0
    private var cloudStartedSelfie = 0, cloudStartedFull = 0
    private var cloudLeft = 0
    // The page's bar: each download queued during the local pass extends its total,
    // and each one settled (landed, rejected or given up) moves it on.
    private var cloudQueued = 0, cloudSettled = 0
    // Weak lone-person candidates held until the local pass ends, then started tallest
    // first in the room the cap has left — see `cloudStrongFirst`.
    private var cloudDeferred: [(asset: PHAsset, n: Int, size: CGFloat)] = []
    private var cloudDeferredCount = 0, cloudDeferredStarted = 0
    // Small-copy downloads that timed out or failed in a row, and the scan time (ms) the
    // link was called slow, 0 until then — see `cloudSlowLinkEnabled`.
    private let cloudStalls = CloudGauge()
    private let cloudSlowAt = CloudGauge()
    /// Matches found so far by type, readable from the download workers — see `cloudTypeFromPreview`.
    final class TypeCounts { private let lock = NSLock(); private var n: [PhotoType: Int] = [:]
        func add(_ t: PhotoType) { lock.lock(); n[t, default: 0] += 1; lock.unlock() }
        func remove(_ t: PhotoType) { lock.lock(); n[t, default: 0] -= 1; lock.unlock() }
        var front: Int { lock.lock(); defer { lock.unlock() }; return n[.front, default: 0] }
        var side: Int { lock.lock(); defer { lock.unlock() }; return n[.side, default: 0] } }
    private let typeCounts = TypeCounts()
    /// Small copies that passed, waiting for their full download. A worker takes the most
    /// needed one — see `cloudTypeFromPreview`.
    final class CloudPool { private let lock = NSLock(); private var jobs: [CloudJob] = []
        func add(_ job: CloudJob) { lock.lock(); jobs.append(job); lock.unlock() }
        /// Sides first while sides are short, then selfies, unsure ones and fronts still wanted,
        /// fronts last once enough are in; ties go to the newer photo. With
        /// `cloudFrontSkipWhenEnough` a clear front past the line comes back marked skipped.
        func take(front: Int, side: Int, skipFronts: Bool) -> CloudJob? {
            lock.lock(); defer { lock.unlock() }
            guard !jobs.isEmpty else { return nil }
            func rank(_ j: CloudJob) -> Int {
                switch j.look ?? "unsure" {
                case "side": return side < ViewController.cloudSideEnough ? 0 : 2
                case "front": return front < ViewController.cloudFrontEnough ? 1 : 3
                default: return 1
                }
            }
            var best = 0
            for (i, j) in jobs.enumerated() where rank(j) < rank(jobs[best]) || (rank(j) == rank(jobs[best]) && j.n < jobs[best].n) { best = i }
            let job = jobs.remove(at: best)
            if job.look == "front", front >= ViewController.cloudFrontEnough, skipFronts { job.frontSkipped = true }
            return job
        }
        func drain() -> [CloudJob] { lock.lock(); defer { lock.unlock() }; let left = jobs; jobs = []; return left } }
    private let cloudPool = CloudPool()
    private let cloudFullQueue: OperationQueue
    private var cloudReplayed = 0, cloudFrontsSkipped = 0
    /// A further pass for the same selfie — see `cloudFrontFetchOnFurtherPass`.
    private let furtherPass: Bool
    /// Clear fronts past `cloudFrontEnough` are left unfetched, except on a further pass.
    private let skipFronts: Bool
    /// Photos past `scanPhotoCap`, left for a further pass.
    private let libraryLeft: Int
    private var cloudPreviewLooks: [String: Int] = [:]
    private var cloudSlowLink: Bool { cloudSlowAt.value > 0 }
    private var localDone = 0
    private let cloudAllowed: Bool
    private let cloudCap: Int
    private let cloudQueue: OperationQueue
    private var cloudPreviewOut = 0
    /// iCloud-only photos skipped on their thumbnail, by reason: nobody, several, short, noFace — for the summary.
    private var cloudThumbnailOut: [String: Int] = [:]
    private var cloudOnly = 0
    // Second head-to-toe checks at the larger render — see `lastBodyRetry`.
    private var bodyRetried = 0
    /// The second look at the head on photos with no face.
    private var faceRetried = 0
    private var faceRetryFound = 0
    private var faceRetryMatched = 0
    private var bodyRescued = 0
    // Mirror shots: more than one face, all the shopper's — see `sameShopperFacesMax`.
    private var sameShopper = 0
    // Matched selfies under `selfieEyeSpacingPixels`.
    private var selfieSmallEyes = 0
    // Matches kept out for a face the Muse cannot use.
    private var unusableFace = 0
    // The same, per gate.
    private var unusableGates: [String: Int] = [:]
    // Matched selfies the classifier marked with a head covering or an
    // object over the face — see `MuseScore.coverLabels`.
    private var coverHints = 0
    // Matched selfies whose focal length was assumed — see `assumedFocal35mm`.
    private var focalAssumed = 0
    // Eye openness of each clean matched selfie, for the relative gate.
    private var selfieOpenness: [String: Float] = [:]
    // Matched selfies the segmenter read, and how many sat over each
    // cover limit.
    private var coverRead = 0
    private var coverFacts: [String: Int] = [:]
    // Skipped from the library record alone — see `shapeReject`.
    private var skippedShape = 0

    // One entry per photo the scan looked at, saying what happened to it and the
    // readings behind it, for the scan report (test builds only: see `ScanReport.url`).
    // The page and production never see it. Filenames are added at the end.
    private let tracing = ScanReport.url != nil
    private var trail: [String: [String: Any]] = [:]
    /// Records what happened to `asset`. A later call for the same photo replaces the
    /// outcome but keeps what was noted before, so a late verdict adds to the picture.
    private func note(_ asset: PHAsset, _ outcome: String, _ extra: [String: Any] = [:]) {
        guard tracing else { return }
        var entry = trail[asset.localIdentifier] ?? [
            "px": "\(asset.pixelWidth)x\(asset.pixelHeight)",
            "taken": asset.creationDate.map { ISO8601DateFormatter().string(from: $0) } ?? "",
        ]
        entry["outcome"] = outcome
        for (key, value) in extra { entry[key] = value }
        trail[asset.localIdentifier] = entry
    }
    /// A memory and thermal reading at this point of the scan, for the report.
    private func sample() {
        let mb = ViewController.residentMB()
        memoryPeak = max(memoryPeak, mb)
        let parkedMB = cloudParkedBytes.value / 1_048_576
        cloudParkedPeakMB = max(cloudParkedPeakMB, parkedMB)
        thermalPeak = max(thermalPeak, ProcessInfo.processInfo.thermalState.rawValue)
        if tracing { memoryTrace.append([elapsedMs(since: startedAt), mb, ViewController.footprintMB(), ViewController.availableMB(), parkedMB]) }
    }
    private static func thermalName(_ raw: Int) -> String { ["nominal", "fair", "serious", "critical"][min(max(raw, 0), 3)] }
    private static func freeDiskMB() -> Int {
        let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return Int((values?.volumeAvailableCapacityForImportantUsage ?? 0) / 1_048_576)
    }
    /// Timing and device readings for the report's `checks`, where ids are allowed (the page's
    /// `summary` carries counts only).
    private func timingChecks() -> [String: Any] {
        let slowest = trail.compactMap { key, entry -> (String, Int, String, String)? in
            guard let ms = entry["judgeMs"] as? Int else { return nil }
            return (String(key.prefix(8)), ms, entry["outcome"] as? String ?? "", entry["pass"] as? String ?? "")
        }.sorted { $0.1 > $1.1 }.prefix(10)
        return ["memoryTrace": memoryTrace,
                "slowest": slowest.map { ["id": $0.0, "ms": $0.1, "outcome": $0.2, "pass": $0.3] }]
    }
    /// `note` for a photo `matchPerson` just ran: its outcome with everything it measured.
    private func noteExamined(_ asset: PHAsset, _ outcome: String, _ extra: [String: Any] = [:]) {
        guard tracing else { return }
        var fields = controller?.lastTrace ?? [:]
        fields["shopperFaces"] = controller?.lastShopperFaces ?? 1
        if let retry = controller?.lastBodyRetry { fields["bodyRetryHeadToToe"] = retry }
        if controller?.lastLoadLocalCopy == true { fields["fromSmallLocalCopy"] = true }
        fields["fromICloud"] = controller?.lastLoadFromCloud ?? false
        note(asset, outcome, fields.merging(extra) { _, new in new })
    }
    // No-matches decided before body pose.
    private var earlyNoMatch = 0
    private var memoryPeak: Int
    // Where the time went and what the phone was like, for a slow scan read later — see `summary`.
    private var inCloudPass = false
    private var localPassMs = 0, localJudgeMs = 0, cloudJudgeMs = 0, cloudWaitOnlyMs = 0, storeSaveMs = 0
    private var memoryAtStartMB = 0, memoryAtCloudStartMB = 0
    private var thermalPeak = 0
    /// `[atMs, residentMB, footprintMB, availableMB, parkedMB]` every 25 local photos and every
    /// iCloud photo (report only): what the app holds, what iOS charges it with, how much more
    /// it may take, and how much of it is downloaded photos waiting to be read.
    private var memoryTrace: [[Int]] = []

    // Photos the store decided without a load, and iCloud candidates it skipped.
    private var storeDecided = 0
    private var storeCloudSkipped = 0

    // The iCloud pass's counts.
    private var cloudDownloaded = 0
    // The first and last iCloud download: the photo's capture date, and when
    // it landed, in ms from the start of the scan. For the scan summary.
    private var cloudFirstDownloaded: (day: String?, atMs: Int)?
    private var cloudLastDownloaded: (day: String?, atMs: Int)?
    private var cloudFailed = 0
    // Failures by reason (`LoadResult.cloudFailure`): diskFull, timedOut, other.
    private var cloudFailures: [String: Int] = [:]
    private var cloudPassStarted = Date.distantPast

    // What the end-of-scan gates decided — see `applyEndOfScanGates`.
    private var eyeDropped: [String] = []
    private var eyeBaseline: Float?
    private var blurDropped: [String] = []
    private var blurBaseline: Float?
    private var gapCut: Float?
    private var gapDropped: [String] = []
    private var weakCut = false
    private var ownKept: [String] = []
    private var gazeRescored: [String] = []
    private var libraryRest: (yaw: Float, pitch: Float)?
    /// The shopper's usual frown reading, the line drawn from it, and the selfies it rescored.
    private var frownBaseline: Float?
    private var frownLine: Float?
    private var frownSelfies = 0
    private var frownRescored: [String] = []
    /// The close selfies the blur gate compared, and the selfies the gaze rest point came from.
    private var blurShown: [(id: String, detail: Float)] = []
    private var gazeSelfies = 0

    /// Reads the cloud limits and resets the controller's per-scan timers, so build it on the scan queue.
    init(controller: ViewController?, assets: [PHAsset], monthsBack: Int, generation: Int, store: ScanStore?, startedAt: Date, furtherPass: Bool = false, libraryLeft: Int = 0) {
        self.furtherPass = furtherPass
        self.libraryLeft = libraryLeft
        skipFronts = ViewController.cloudFrontSkipWhenEnough && !(furtherPass && ViewController.cloudFrontFetchOnFurtherPass)
        self.controller = controller
        self.assets = assets
        self.total = assets.count
        self.monthsBack = monthsBack
        self.generation = generation
        self.store = store
        self.startedAt = startedAt
        cloudAllowed = ViewController.cloudDownloadsAllowed
        cloudCap = ViewController.cloudDownloadCap
        // At the scan's own priority: the scan waits on these at the end, and a
        // lower class there is a priority inversion. The queue caps what runs
        // at once, so no thread is parked on a semaphore.
        let queue = OperationQueue()
        queue.name = "co.getswan.gallery.cloud"
        queue.qualityOfService = .userInitiated
        queue.maxConcurrentOperationCount = ViewController.cloudOnMobile ? ViewController.cloudParallelMobile : ViewController.cloudParallel
        cloudQueue = queue
        // Full downloads, taken from the pool by need — see `cloudTypeFromPreview`.
        let fullQueue = OperationQueue()
        fullQueue.name = "co.getswan.gallery.cloud.full"
        fullQueue.qualityOfService = .userInitiated
        fullQueue.maxConcurrentOperationCount = queue.maxConcurrentOperationCount
        cloudFullQueue = fullQueue
        controller?.cloudLargerDownloads = 0
        controller?.cloudLargerSkipped = 0
        controller?.cloudLargerPhoneCopy = 0
        controller?.stageMs = [:]
        memoryPeak = ViewController.residentMB()
        memoryAtStartMB = memoryPeak
        memoryWarningObserver = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification,
                                                                        object: nil, queue: nil) { [weak self] _ in self?.memoryWarnings += 1 }
        FaceRecognizer.timing = { [weak controller] stage, ms in controller?.stageMs[stage, default: 0] += ms }
    }

    deinit { if let observer = memoryWarningObserver { NotificationCenter.default.removeObserver(observer) } }

    /// The whole scan, in order. Stops quietly when a newer scan has replaced this one.
    func run() {
        let localStarted = Date()
        guard localPass() else { return }
        localPassMs = elapsedMs(since: localStarted)
        startDeferred()
        guard cloudPass() else { return }

        // Not for a scan another one has replaced: its records are already
        // in the newer store, and two writers on one file help nobody.
        if controller?.scanGeneration == generation {
            let saveStarted = Date()
            store?.save()
            storeSaveMs = elapsedMs(since: saveStarted)
        }

        let cloudWaited = Date().timeIntervalSince(cloudPassStarted)
        let elapsed = Date().timeIntervalSince(startedAt)
        let rate = Double(examined) / max(elapsed, 0.001)

        applyEndOfScanGates()
        // What this scan found, for the next one to replay without a download — see `cloudReplayMatches`.
        if ViewController.cloudReplayMatches, controller?.scanGeneration == generation {
            var kept: [String: ReplayStore.Match] = [:]
            for id in matchedIds { if let score = matchScores[id] { kept[id] = ReplayStore.Match(score: score, dupGroup: dupGroups[id] ?? id, analysis: ScanAnalysisStore.analysis(for: id)) } }
            ReplayStore.replace(with: kept)
        }
        finishScan(elapsed: elapsed, rate: rate, cloudWaited: cloudWaited)
    }

    // MARK: - Messages and payloads

    /// Sends `message` to the page on the main queue, if the controller is still there.
    private func sendOnMain(_ message: [String: Any]) {
        DispatchQueue.main.async { [weak controller = self.controller] in
            controller?.sendToWeb(message)
        }
    }

    /// Tells the page how far the scan has got, on the main queue.
    private func sendProgress(done: Int) {
        localDone = done
        sendOnMain(["type": "onGalleryScanProgress", "payload": ["done": done + cloudSettled, "total": total + cloudQueued]])
    }

    /// Progress for photo `n`, at most every quarter second and always for the last.
    private func reportProgress(_ n: Int) {
        // Throttled by time, not photo count: per-photo cost varies too
        // much for "every Nth" to give a predictable update rate.
        if Date().timeIntervalSince(lastReport) > 0.25 || n == total {
            lastReport = Date()
            sendProgress(done: n)
        }
    }

    /// One `onGalleryMatchFound` payload: the match itself, then its score and score fields when it has them.
    private static func matchPayload(id: String, type: PhotoType, isFullBody: Bool, kneeUp: Bool = false, cropped: Bool = false, distance: Float, dupGroup: String,
                                     rescored: Bool = false, done: Int, total: Int,
                                     score: Float?, fields: [String: Any]?) -> [String: Any] {
        var payload: [String: Any] = ["assetId": id,
                                      "type": type.rawValue,
                                      "isFullBody": isFullBody,
                                      // A knee-length side; the page picks it only when no head-to-toe photo is left.
                                      "kneeUp": kneeUp,
                                      // Shown and sent as its crop; the page fills the tile behind it.
                                      "cropped": cropped,
                                      // Lower is closer; the page falls back to
                                      // it when no score is sent.
                                      "distance": distance,
                                      // Same for every photo that repeats one shot;
                                      // the page pre-selects one per group.
                                      "dupGroup": dupGroup,
                                      "done": done,
                                      "total": total]
        if rescored { payload["rescored"] = true }
        // Higher is better. The page pre-selects the top of each type by it.
        if let score { payload["score"] = score }
        if let fields { payload.merge(fields) { _, new in new } }
        return payload
    }

    // MARK: - Scan store

    /// Writes a photo's verdict to the store — see `ScanStore`. A candidate keeps its
    /// face vectors, so a later scan can compare them with its selfie without a load.
    private func remember(_ asset: PHAsset, _ verdict: ScanStore.Verdict, note: String? = nil) {
        guard let store else { return }
        if verdict == .candidate {
            guard let faces = controller?.lastEmbeddings, !faces.isEmpty else { return }
            store.remember(asset, .candidate, faces: faces)
        } else {
            store.remember(asset, verdict, note: note)
        }
    }

    /// Counts a photo the store already knows, without loading it; false when it must be loaded.
    private func decideFromStore(_ asset: PHAsset) -> Bool {
        guard let store, let record = store.record(for: asset) else { return false }
        func decided() -> Bool {
            storeDecided += 1
            note(asset, "store:\(record.verdict.rawValue)", ["why": "decided by an earlier scan's stored verdict, not looked at again; clear the scan store to re-test"])
            return true
        }
        switch record.verdict {
        case .noFace:
            // From before the second look at the head existed: looked at once more.
            return false
        case .noFaceChecked: noFace += 1; return decided()
        case .group: groupSkipped += 1; return decided()
        case .faceTooSmall: tooSmall += 1; return decided()
        case .otherPeople: otherPeople += 1; return decided()
        case .animal: animals += 1; return decided()
        case .notFullBody: notFullBody += 1; return decided()
        case .unusableFace: unusableFace += 1; return decided()
        case .tooLarge: tooLargeSkipped += 1; return decided()
        case .sensitive: sensitiveSkipped += 1; return decided()
        case .cloudThumbnail, .cloudSmallCopy:
            // Only while the photo still has no copy on the phone: decided
            // in the iCloud branch, once the load has failed.
            return false
        case .candidate:
            guard let reference = controller?.referenceEmbedding else { return false }
            let distances = store.distances(record, to: reference)
            guard let best = distances.min() else { return false }
            // Several faces: every one must be the shopper, as in `matchPerson`.
            // With the crop on, exactly one of up to `groupCropMaxFaces` faces under the cut
            // loads the photo for the crop route instead.
            if distances.count > 1, distances.count <= ViewController.groupCropMaxFaces,
               ViewController.shopperFace(distances) != nil { return false }
            if distances.count > 1, distances.contains(where: { $0 >= ViewController.matchThreshold }) {
                groupSkipped += 1
                return decided()
            }
            guard best >= ViewController.matchThreshold else { return false }
            noMatch += 1
            note(asset, "store:noMatch", ["distance": twoPlaces(best), "why": "stored face vector too far from this selfie (cut \(ViewController.matchThreshold))"])
            scoredDistances.append(best)
            if best < ViewController.gapCutCeiling,
               let index = distances.firstIndex(of: best), index < record.vectors.count {
                nearFaces.append((asset.localIdentifier, best, record.vectors[index]))
            }
            if let closest = closestNoMatch, closest <= best {} else { closestNoMatch = best }
            if best - ViewController.matchThreshold <= 0.1 { nearMisses += 1 }
            storeDecided += 1
            return true
        }
    }

    // MARK: - One photo

    /// One loaded photo through every gate. Shared by the local pass and the
    /// iCloud pass, so a downloaded photo faces exactly the same checks.
    private func examine(_ asset: PHAsset, _ image: UIImage, n: Int) {
        let began = Date()
        defer {
            // How long this photo's checks took, and when in the scan — see `timingChecks`.
            let ms = elapsedMs(since: began)
            if inCloudPass { cloudJudgeMs += ms } else { localJudgeMs += ms }
            if tracing, var entry = trail[asset.localIdentifier] {
                entry["judgeMs"] = ms
                entry["atMs"] = elapsedMs(since: startedAt)
                entry["pass"] = inCloudPass ? "cloud" : "local"
                entry["footprintMB"] = ViewController.footprintMB()
                trail[asset.localIdentifier] = entry
            }
        }
        if controller?.lastLoadLocalCopy == true { localCopies += 1 }

        guard let outcome = controller?.matchPerson(in: image, asset: asset) else { return }
        if let retry = controller?.lastScanFaceRetry {
            faceRetried += 1
            if retry == "found" { faceRetryFound += 1 }
        }
        if let copies = controller?.lastShopperFaces, copies > 1 {
            sameShopper += 1
        }
        if let rescued = controller?.lastBodyRetry {
            bodyRetried += 1
            if rescued { bodyRescued += 1 }
        }

        switch outcome {
        case .noFace:
            noFace += 1
            noteExamined(asset, "noFace")
            // The verdict says the head was looked at too, so it is not looked at again.
            remember(asset, .noFaceChecked)

        case .group(let faceCount):
            groupSkipped += 1
            noteExamined(asset, "group", ["why": "\(faceCount) faces and not all the shopper's"])
            // More faces than the mirror and crop rules take, or a face that
            // could not be embedded, is a group whoever the shopper is; fewer
            // are a group only against this selfie, so their vectors are kept.
            let facesTried = max(ViewController.sameShopperFacesMax, ViewController.groupCropMaxFaces)
            remember(asset, faceCount > facesTried || (controller?.lastEmbeddings.isEmpty ?? true) ? .group : .candidate)

        case .faceTooSmall(let pixels):
            tooSmall += 1
            noteExamined(asset, "faceTooSmall", ["why": "widest face \(pixels)px, under \(Int(ViewController.minFacePixels)) even after the larger render"])
            remember(asset, .faceTooSmall)

        case .otherPeople:
            otherPeople += 1
            noteExamined(asset, "otherPeople")
            // One face: someone else is in the photo whoever the shopper
            // is. Several faces all the shopper's: only against this selfie.
            remember(asset, (controller?.lastShopperFaces ?? 1) == 1 ? .otherPeople : .candidate)

        case .animal(let label, _):
            animals += 1
            noteExamined(asset, "animal", ["why": "\(label) beside the shopper"])
            // Decided by the photo alone, whoever the shopper is.
            remember(asset, .animal)

        case .notFullBody(let body):
            notFullBody += 1
            noteExamined(asset, "notFullBody", ["bodyAtGate": ViewController.bodyTrace(body)])
            // Final once the larger render was tried, or when nothing
            // could trigger that retry. Otherwise a match by a later
            // selfie could still rescue it, so the vectors are kept.
            remember(asset, controller?.lastBodyRetry != nil || !body.headSeen || body.lowerJoints < 1 ? .notFullBody : .candidate)

        case .scored(let distances, let body, let type, let museScore):
            let distance = distances.min()!
            if controller?.lastScanFaceRetry == "found", distance < ViewController.matchThreshold { faceRetryMatched += 1 }
            noteExamined(asset, "scored", ["distance": twoPlaces(distance), "distances": distances.map { twoPlaces($0) },
                                           "type": type.rawValue, "cut": ViewController.matchThreshold,
                                           "earlyNoMatch": controller?.lastEarlyNoMatch ?? false,
                                           "score": (museScore.map { twoPlaces($0.value) } as Any?) ?? NSNull(),
                                           "isFullBody": body.isHeadToToe])
            // Saved as a candidate first; the final verdicts below overwrite it.
            remember(asset, .candidate)
            // The gap rule sees clean faces only: covered or strained faces
            // land between the shopper's photos and strangers.
            let unusable = museScore?.filter
            if unusable == nil && museScore?.demoted != true { scoredDistances.append(distance) }
            // The closest face's vector, for the own-photo check. Clean faces only.
            if unusable == nil, museScore?.demoted != true, distance < ViewController.gapCutCeiling,
               let vectors = controller?.lastEmbeddings, vectors.count == distances.count,
               let index = distances.firstIndex(of: distance) {
                nearFaces.append((asset.localIdentifier, distance, vectors[index]))
            }
            if distance < ViewController.matchThreshold, type == .selfie, let museScore {
                if museScore.coverHint { coverHints += 1 }
                if museScore.focalAssumed { focalAssumed += 1 }
                if let cover = museScore.cover {
                    coverRead += 1
                    if cover.hairline >= ViewController.coverHairlineLimit { coverFacts["hairline", default: 0] += 1 }
                    if cover.jaw >= ViewController.coverJawLimit { coverFacts["jaw", default: 0] += 1 }
                    if cover.face >= ViewController.coverFaceLimit { coverFacts["face", default: 0] += 1 }
                }
            }

            if distance >= ViewController.matchThreshold {
                note(asset, "noMatch", ["why": "face distance \(twoPlaces(distance)) is at or over the cut \(ViewController.matchThreshold)"])
                noMatch += 1
                if controller?.lastEarlyNoMatch == true { earlyNoMatch += 1 }
                if let closest = closestNoMatch, closest <= distance {} else { closestNoMatch = distance }
                if distance - ViewController.matchThreshold <= 0.1 { nearMisses += 1 }
                // Kept for the session rescue: a clean, scored side just past the cut.
                if ViewController.sessionRescueEnabled, type == .side, distance < ViewController.sessionRescueMaxDistance,
                   let museScore, museScore.filter == nil, museScore.demoted != true, controller?.isSensitiveContent(image) != true {
                    rescueCandidates.append(RescueCandidate(asset: asset, distance: distance, type: type, body: body, museScore: museScore,
                                                            // `(…)` so this is Optional.flatMap over the whole list, not Array.flatMap over each vector.
                                                            crop: controller?.lastCropBox,
                                                            vector: (controller?.lastEmbeddings).flatMap { vs in vs.count == distances.count ? distances.firstIndex(of: distance).map { vs[$0] } : nil }))
                }
            } else if controller?.isSensitiveContent(image) == true {
                sensitiveSkipped += 1
                note(asset, "sensitive")
                remember(asset, .sensitive)
            } else if let why = unusable {
                note(asset, "unusableFace", ["why": why])
                // Before sizing: nothing is fetched for a photo that
                // will not be shown.
                unusableFace += 1
                unusableGates[why, default: 0] += 1
                remember(asset, .unusableFace)
            } else if hiddenAtSizing(asset) {
                // Hidden: its original cannot be sent as it is.
                note(asset, "hiddenAtSizing", ["why": "matched, but its original could not be sent (too large, unavailable or low data)"])
            } else {
                note(asset, "matched")
                matchedIds.append(asset.localIdentifier)
                if controller?.lastGroupCropped == true { groupRescued += 1 }
                let orderFields = ViewController.orderFields(asset: asset, type: type, score: museScore)
                let scoreFields = museScore.map { $0.breakdown.merging(orderFields) { _, new in new } }
                matchScores[asset.localIdentifier] = (distance, type, museScore?.value, scoreFields)
                if museScore?.tilted == true { tiltedMatches += 1 }
                var dupGroup = asset.localIdentifier
                if let fingerprint = ViewController.featurePrint(of: image) {
                    var nearest: (id: String, distance: Float)?
                    for other in featurePrints {
                        var d: Float = 1
                        guard (try? other.print.computeDistance(&d, to: fingerprint)) != nil else { continue }
                        if nearest == nil || d < nearest!.distance { nearest = (other.id, d) }
                    }
                    if let nearest, nearest.distance < ViewController.duplicateDistance {
                        dupGroup = dupGroups[nearest.id] ?? nearest.id
                        duplicates += 1
                    }
                    featurePrints.append((asset.localIdentifier, fingerprint))
                }
                dupGroups[asset.localIdentifier] = dupGroup

                // Kept so the tap that follows does not reload the photo
                // and re-run pose detection for answers already in hand.
                ScanAnalysisStore.store(ScanAnalysis(type: type, body: body, crop: controller?.lastCropBox),
                                        id: asset.localIdentifier)
                found[type, default: 0] += 1
                typeCounts.add(type)
                if type == .selfie, let museScore { selfieScores[asset.localIdentifier] = museScore }
                if type == .selfie, let detail = museScore?.expression?.faceDetail,
                   let cm = museScore?.cameraCm, cm <= ViewController.relativeBlurMaxCm { selfieDetail[asset.localIdentifier] = detail }
                // The more closed eye, for the relative gate at the end.
                if type == .selfie, let e = museScore?.expression {
                    selfieOpenness[asset.localIdentifier] = 1 - e.blinkMax
                }
                // Counted for the summary — see `selfieSmallEyes`.
                if type == .selfie, (controller?.lastEyeSpacing ?? ViewController.selfieEyeSpacingPixels) < ViewController.selfieEyeSpacingPixels { selfieSmallEyes += 1 }

                // Streamed as found so the grid fills during the scan: the id and its
                // verdict only, the page fetches its own pixels. A match the gap rule
                // could still withdraw is held back, so no tile vanishes.
                let held = distance >= ViewController.gapCutFloor
                if held {
                    heldIds.append(asset.localIdentifier)
                } else {
                    sendOnMain(["type": "onGalleryMatchFound",
                                "payload": Self.matchPayload(id: asset.localIdentifier, type: type, isFullBody: body.isHeadToToe, kneeUp: body.kneeUp, cropped: controller?.lastCropBox != nil,
                                                             distance: distance, dupGroup: dupGroup, done: max(n, localDone) + cloudSettled, total: total + cloudQueued,
                                                             score: museScore?.value, fields: scoreFields)])
                }
            }
        }
    }

    /// Sizes a matched photo's original; true when the photo is hidden because it cannot be sent as it is.
    private func hiddenAtSizing(_ asset: PHAsset) -> Bool {
        let check = controller?.checkOriginal(asset) ?? .unavailable(.unreadable)
        switch check {
        case .fits:
            return false
        case .tooLarge:
            tooLargeSkipped += 1
            remember(asset, .tooLarge)
            return true
        case .unavailable(let reason):
            let megapixels = Double(asset.pixelWidth * asset.pixelHeight) / 1_000_000
            if reason == .tooSlow, megapixels <= Original.sizeByPixelsMaxMegapixels {
                sizedByPixels += 1
                return false
            }
            noOriginal += 1
            return true
            return true
        }
    }

    // MARK: - Local pass

    /// Every photo in the window, newest first, from the phone's own copies; iCloud-only
    /// candidates start downloading for the iCloud pass. False when the scan was superseded.
    private func localPass() -> Bool {
        let prefetchQueue = DispatchQueue(label: "co.getswan.gallery.prefetch", qos: .userInitiated)
        var ahead: (index: Int, group: DispatchGroup, box: ViewController.LoadBox)?
        for index in 0..<total {
            // Abandons the scan outright: a superseded scan that still reported
            // would overwrite the live one.
            guard controller?.scanGeneration == generation else {
                return false
            }

            autoreleasepool {
                let asset = assets[index]
                let n = index + 1

                examined += 1

                if let shape = ViewController.shapeReject(asset) {
                    skippedShape += 1
                    note(asset, "shape", ["why": shape])
                    return
                }

                // Known from an earlier scan — see `ScanStore`: counted without
                // a load. A decode already started for it finishes unused.
                if decideFromStore(asset) {
                    ahead = nil
                    // The page's progress still moves while known photos fly by.
                    reportProgress(n)
                    return
                }

                // The photo decoded ahead of time during the previous photo; else
                // loaded now. Either way the next
                // one starts decoding before this one is examined.
                let loaded: ViewController.LoadResult? = controller?.timed("load") {
                    if let ahead, ahead.index == index {
                        ahead.group.wait()
                        return ahead.box.result
                    }
                    return controller?.loadPhotoResult(asset: asset)
                } ?? nil
                ahead = nil
                if index + 1 < total {
                    let nextAsset = assets[index + 1]
                    // No decode for a photo the store will most likely decide
                    // without one; a candidate that turns out to match loads then.
                    let known = store?.record(for: nextAsset).map { $0.verdict != .cloudThumbnail && $0.verdict != .cloudSmallCopy } ?? false
                    if ViewController.shapeReject(nextAsset) == nil, !known {
                        let group = DispatchGroup(), box = ViewController.LoadBox()
                        group.enter()
                        prefetchQueue.async { [weak controller = self.controller] in
                            box.result = controller?.loadPhotoResult(asset: nextAsset); group.leave()
                        }
                        ahead = (index + 1, group, box)
                    }
                }
                controller?.applyLoad(loaded)

                guard let image = loaded?.image else {
                    notLoaded(asset, n: n)
                    return
                }
                examine(asset, image, n: n)
                if n % 25 == 0 { sample() }
                store?.saveIfDue()

                reportProgress(n)
            }
        }
        return true
    }

    /// A photo with no copy on the phone: skipped, or — when its thumbnail is shaped
    /// like a selfie or a lone standing person — downloaded for the iCloud pass.
    private func notLoaded(_ asset: PHAsset, n: Int) {
        let note = controller?.lastLoadNote ?? ""
        if note.hasPrefix("in iCloud") { cloudOnly += 1 }
        // A match from the last scan, sent again without a download when the store's face
        // vectors still match this selfie — see `cloudReplayMatches`.
        if ViewController.cloudReplayMatches, note.hasPrefix("in iCloud"), let replay = ReplayStore.match(for: asset.localIdentifier),
           let store, let record = store.record(for: asset), record.verdict == .candidate,
           let reference = controller?.referenceEmbedding {
            let distances = store.distances(record, to: reference)
            if let best = distances.min(), best < ViewController.matchThreshold, !distances.contains(where: { $0 >= ViewController.matchThreshold }) {
                let id = asset.localIdentifier
                let score: MatchScore = (best, replay.score.type, replay.score.score, replay.score.breakdown)
                matchedIds.append(id)
                matchScores[id] = score
                dupGroups[id] = replay.dupGroup
                found[score.type, default: 0] += 1
                typeCounts.add(score.type)
                if let analysis = replay.analysis, ScanAnalysisStore.analysis(for: id) == nil { ScanAnalysisStore.store(analysis, id: id) }
                cloudReplayed += 1
                self.note(asset, "matched", ["why": "replayed from the last scan, not downloaded again", "distance": twoPlaces(best), "type": score.type.rawValue])
                // Held back under the gap cut like any other match; the selfie gates that need
                // a fresh score skip a replayed selfie.
                if best >= ViewController.gapCutFloor {
                    heldIds.append(id)
                } else {
                    sendOnMain(["type": "onGalleryMatchFound",
                                "payload": Self.matchPayload(id: id, type: score.type, isFullBody: replay.analysis?.body.isHeadToToe ?? true,
                                                             kneeUp: replay.analysis?.body.kneeUp ?? false, cropped: replay.analysis?.crop != nil,
                                                             distance: best, dupGroup: replay.dupGroup, done: max(n, localDone) + cloudSettled, total: total + cloudQueued,
                                                             score: score.score, fields: score.breakdown)])
                }
                return
            }
        }
        self.note(asset, "noImage", ["why": note.isEmpty ? "no copy could be loaded" : note])
        // Limited access: the user picked these by hand, so every iCloud-only one is fetched
        // and judged, whatever its thumbnail or an earlier scan's thumbnail verdict said.
        if ViewController.limitedDownloadsAll, controller?.isLimitedAccess == true, note.hasPrefix("in iCloud") {
            startCloudJob(asset, n: n, kind: "shared")
            return
        }
        // Judged on its thumbnail or small copy by an earlier scan and
        // still only in iCloud — see `ScanStore`: no test, no download.
        if let store, let record = store.record(for: asset),
           record.verdict == .cloudThumbnail || record.verdict == .cloudSmallCopy {
            storeCloudSkipped += 1
            noImage += 1
            self.note(asset, "noImage:store", ["why": "iCloud-only, judged on its thumbnail by an earlier scan (\(record.verdict.rawValue)) and not downloaded"])
            return
        }
        // A thumbnail shaped like a selfie or a lone standing person is worth a
        // download, started now within the caps and the ceiling. Anything else is skipped.
        let thumb = controller?.lastLoadThumbnail
        let selfieShape = thumb.flatMap { controller?.selfieShape($0) }
        let fullShape = thumb.flatMap { controller?.fullLengthShape($0) }
        if let thumb,
           let kind: String = (selfieShape?.passes == true ? "selfie" : (fullShape?.passes == true ? "full-length" : nil)) {
            cloudCandidates += 1
            if kind == "selfie" { cloudSelfieCandidates += 1 } else { cloudFullCandidates += 1 }
            // A lone person under `cloudStrongLine` waits for the local pass to end — see
            // `cloudStrongFirst`; selfies and taller people start now, as before.
            if ViewController.cloudStrongFirst, kind == "full-length", let fullShape, fullShape.size < ViewController.cloudStrongLine {
                cloudDeferred.append((asset, n, fullShape.size))
                cloudDeferredCount += 1
                return
            }
            startCloudJob(asset, n: n, kind: kind)
            return
        }
        // The reason, for the report: what the full-length test saw (nobody, several people, a
        // person under the line) and what the selfie test saw, with the thumbnail's size.
        var fields: [String: Any] = ["why": "iCloud-only and the thumbnail looks like neither a selfie nor a lone standing person, so it was never downloaded"]
        if let thumb, let fullShape, let selfieShape {
            fields["why"] = (fields["why"] as! String) + " — \(fullShape.why); \(selfieShape.why)"
            fields["thumbPx"] = Int(max(thumb.size.width, thumb.size.height) * thumb.scale)
            fields["people"] = fullShape.found
            fields["tallest"] = (fullShape.size * 100).rounded() / 100
            fields["faces"] = selfieShape.found
            let reason = fullShape.found == 0 ? "nobody" : fullShape.found > 1 ? "several" : "short"
            cloudThumbnailOut[reason, default: 0] += 1
        }
        self.note(asset, "noImage:thumbnail", fields)
        noImage += 1
        // A thumbnail that failed the shape test fails it next time too, until the gate
        // values change — see `ScanStore.cloudGate`; a photo with no thumbnail at all is tried again.
        if note.hasPrefix("in iCloud"), thumb != nil { remember(asset, .cloudThumbnail, note: fullShape?.why) }
    }

    /// Starts one download within the caps, or counts the photo as left. `kind` is
    /// "selfie", "full-length" or "full-length-weak" (a deferred one — see `cloudStrongFirst`).
    private func startCloudJob(_ asset: PHAsset, n: Int, kind: String) {
        let started = cloudStartedSelfie + cloudStartedFull
        let selfieRoom = cloudCap - max(0, ViewController.cloudFullLengthReserve - cloudStartedFull)
        let fits = kind != "selfie" ? started < cloudCap : cloudStartedSelfie < selfieRoom && started < cloudCap
        if cloudAllowed, fits, !cloudSlowLink {
            if kind == "selfie" { cloudStartedSelfie += 1 } else { cloudStartedFull += 1 }
            let job = CloudJob(asset: asset, n: n)
            cloudJobs.append(job)
            cloudQueued += 1
            job.group.enter()
            let startedAt = self.startedAt
            cloudQueue.addOperation { [weak controller = self.controller, cloudFullInFlight = self.cloudFullInFlight, cloudStalls = self.cloudStalls, cloudSlowAt = self.cloudSlowAt, cloudPool = self.cloudPool, cloudFullQueue = self.cloudFullQueue, typeCounts = self.typeCounts, skipFronts = self.skipFronts, cloudParkedBytes = self.cloudParkedBytes] in
                // Small copy first; the full one only for a lone person.
                // Once the link is called slow, a download still queued does not start — see `cloudSlowLinkEnabled`.
                if ViewController.cloudSlowLinkEnabled, cloudSlowAt.value > 0 {
                    job.slowSkipped = true
                    job.group.leave()
                    return
                }
                let preview = controller?.loadFromCloudResult(asset: asset, pixels: ViewController.cloudPreviewPixels, timeout: ViewController.cloudTimeoutNow)
                // Small copies that time out or fail in a row mean a slow link: after
                // `cloudSlowLinkTimeouts` of them no more downloads start — see `cloudSlowLinkEnabled`.
                if ViewController.cloudSlowLinkEnabled {
                    if preview?.image == nil {
                        cloudStalls.add(1)
                        if cloudStalls.value >= ViewController.cloudSlowLinkTimeouts {
                            _ = cloudSlowAt.setOnce(max(1, Int(Date().timeIntervalSince(startedAt) * 1000)))
                        }
                    } else {
                        cloudStalls.set(0)
                    }
                }
                let check: (passes: Bool, note: String, faceRatio: CGFloat, look: String, width: Int, height: Int)? = preview?.image.map { controller?.cloudPreviewPasses($0, kind: kind) ?? (passes: false, note: "", faceRatio: 0, look: "unsure", width: 0, height: 0) }
                if let check, check.passes {
                    // The small copy's face box says how big the face will be at the
                    // scan's size. Under the floor, fetch the bigger copy straight away
                    // (the size the scan would ask for anyway) instead of two downloads.
                    var pixels = ViewController.loadPixels
                    if check.faceRatio > 0, check.faceRatio * pixels < ViewController.minFacePixels * ViewController.cloudFaceEstimateMargin {
                        // The face box is a share of the small copy's width; the size asked for is
                        // the long side — see `largerCopyBySide`.
                        let side = ViewController.largerCopyBySide ? CGFloat(max(check.width, check.height)) / CGFloat(max(check.width, 1)) : 1
                        pixels = min(ViewController.fullResPixels, max(pixels, (ViewController.minFacePixels / check.faceRatio * side * 1.25).rounded(.up)))
                    }
                    job.look = check.look
                    job.pixels = pixels
                    if ViewController.cloudTypeFromPreview {
                        // Into the pool: a worker takes the most needed photo first, sides while
                        // sides are short, clear fronts last or not at all — see `cloudTypeFromPreview`.
                        cloudPool.add(job)
                        cloudFullQueue.addOperation { [weak controller, cloudPool, cloudFullInFlight, typeCounts, skipFronts, cloudParkedBytes] in
                            while let next = cloudPool.take(front: typeCounts.front, side: typeCounts.side, skipFronts: skipFronts) {
                                if next.frontSkipped { next.group.leave(); continue }
                                cloudFullInFlight.add(1)
                                var full = controller?.loadFromCloudResult(asset: next.asset, pixels: next.pixels, timeout: ViewController.cloudTimeoutNow)
                                // Held as JPEG until the scan reads it: decoded images are large,
                                // and many may wait for the local pass to end.
                                next.data = full?.image?.jpegData(compressionQuality: 0.92)
                                cloudParkedBytes.add(next.data?.count ?? 0)
                                full?.image = nil
                                next.box.result = full
                                cloudFullInFlight.add(-1)
                                next.group.leave()
                                break
                            }
                        }
                        // The worker leaves the group for this job.
                        return
                    }
                    cloudFullInFlight.add(1)
                    var full = controller?.loadFromCloudResult(asset: asset, pixels: pixels, timeout: ViewController.cloudTimeoutNow)
                    job.data = full?.image?.jpegData(compressionQuality: 0.92)
                    cloudParkedBytes.add(job.data?.count ?? 0)
                    full?.image = nil
                    job.box.result = full
                    cloudFullInFlight.add(-1)
                } else if let check {
                    job.previewRejected = true
                    job.previewNote = check.note
                } else {
                    job.box.result = preview
                }
                job.group.leave()
            }
        } else {
            cloudLeft += 1
            noImage += 1
            let why = !cloudAllowed ? "downloads not allowed"
                : cloudSlowLink ? "link too slow, downloads stopped"
                : kind == "full-length-weak" ? "weak candidate, no room left under the cap"
                : "download cap reached"
            self.note(asset, "noImage:cloudCap", ["why": "iCloud-only \(kind) candidate, not downloaded: \(why)", "kind": kind])
        }
    }

    /// The held weak candidates, tallest first, in the room left under the cap — see `cloudStrongFirst`.
    private func startDeferred() {
        guard !cloudDeferred.isEmpty else { return }
        for item in cloudDeferred.sorted(by: { $0.size > $1.size }) {
            let before = cloudStartedFull
            startCloudJob(item.asset, n: item.n, kind: "full-length-weak")
            if cloudStartedFull > before { cloudDeferredStarted += 1 }
        }
        cloudDeferred.removeAll()
    }

    // MARK: - iCloud pass

    /// Examines the downloads started in the local pass, waiting up to `cloudTail` (to
    /// `cloudTailMax` while a confirmed photo is still coming). False when superseded.
    private func cloudPass() -> Bool {
        cloudPassStarted = Date()
        inCloudPass = true
        memoryAtCloudStartMB = ViewController.residentMB()
        sample()
        let deadline = cloudPassStarted.addingTimeInterval(ViewController.cloudTail)
        let hardDeadline = cloudPassStarted.addingTimeInterval(ViewController.cloudTailMax)
        if ViewController.cloudHardStop { controller?.cloudLargerDeadline = hardDeadline }
        defer { controller?.cloudLargerDeadline = nil }
        var cloudExtended = false
        for job in cloudJobs {
            guard controller?.scanGeneration == generation else {
                cloudQueue.cancelAllOperations()
                return false
            }
            // On a slow link the scan does not wait: what has landed is read, the rest is left.
            let wait = cloudSlowLink ? 0 : max(0, deadline.timeIntervalSinceNow)
            let waitStarted = Date()
            var arrived = job.group.wait(timeout: .now() + wait) == .success
            // Past the base wait: keep going in short steps while a confirmed
            // photo is still coming down, up to `cloudTailMax`. Each step pings
            // the page so its stall timer stays quiet.
            while !arrived, hardDeadline.timeIntervalSinceNow > 0, cloudFullInFlight.value > 0, !cloudSlowLink {
                if !cloudExtended {
                    cloudExtended = true
                }
                sendProgress(done: total)
                let step = min(2, max(0, hardDeadline.timeIntervalSinceNow))
                arrived = job.group.wait(timeout: .now() + step) == .success
            }
            cloudWaitOnlyMs += elapsedMs(since: waitStarted)
            // Settled either way below; the bar moves on whatever became of the download.
            cloudSettled += 1
            defer { sendProgress(done: total) }
            guard arrived else {
                cloudLeft += 1
                noImage += 1
                note(job.asset, "noImage:cloudTimeout", ["why": "iCloud download had not finished when the scan stopped waiting"])
                continue
            }
            if let look = job.look { cloudPreviewLooks[look, default: 0] += 1 }
            if job.frontSkipped {
                cloudLeft += 1
                noImage += 1
                cloudFrontsSkipped += 1
                note(job.asset, "noImage:cloudCap", ["why": "iCloud-only candidate, not downloaded: looks like a front and enough fronts are in (cloudFrontEnough)", "kind": "front"])
                continue
            }
            if job.slowSkipped {
                cloudLeft += 1
                noImage += 1
                note(job.asset, "noImage:cloudCap", ["why": "iCloud-only candidate, not downloaded: link too slow, downloads stopped"])
                continue
            }
            if job.previewRejected {
                cloudPreviewOut += 1
                note(job.asset, "cloudPreviewRejected", ["why": job.previewNote])
                remember(job.asset, .cloudSmallCopy, note: job.previewNote)
                continue
            }
            autoreleasepool {
                if let data = job.data { job.box.result?.image = UIImage(data: data); job.data = nil; cloudParkedBytes.add(-data.count) }
                controller?.applyLoad(job.box.result)
                guard let image = job.box.result?.image else {
                    cloudFailed += 1
                    cloudFailures[job.box.result?.cloudFailure ?? "other", default: 0] += 1
                    note(job.asset, "noImage:cloudFailed", ["why": "iCloud download failed: \(job.box.result?.cloudFailure ?? "other")"])
                    noImage += 1
                    return
                }
                cloudDownloaded += 1
                let landed = (day: ViewController.captureDay(job.asset.creationDate), atMs: elapsedMs(since: startedAt))
                if cloudFirstDownloaded == nil { cloudFirstDownloaded = landed }
                cloudLastDownloaded = landed
                examine(job.asset, image, n: job.n)
                sample()
            }
        }
        // Nothing reads a download that lands after the deadline: the jobs
        // still queued are dropped here instead of running on in the
        // background. The few already in flight finish within their timeout.
        cloudQueue.cancelAllOperations()
        cloudFullQueue.cancelAllOperations()
        for job in cloudPool.drain() { job.group.leave() }
        return true
    }

    // MARK: - End-of-scan gates

    /// Takes `ids` out of the final list and the type counts. With `gate`, also out of
    /// the held list, and counted as unusable faces under that gate's name.
    private func withdraw(_ ids: [String], gate: String? = nil) {
        let droppedSet = Set(ids)
        matchedIds.removeAll { droppedSet.contains($0) }
        if gate != nil { heldIds.removeAll { droppedSet.contains($0) } }
        for id in ids { if let score = matchScores[id] { found[score.type, default: 0] -= 1; typeCounts.remove(score.type) } }
        if let gate {
            unusableFace += ids.count
            unusableGates[gate, default: 0] += ids.count
        }
    }

    /// The gates that need every match in: the relative eye and blur gates, the gap
    /// rule with the own-photo keep, and the shopper's own gaze resting point.
    private func applyEndOfScanGates() {
        // Relative eye gate: withdraws a selfie whose more
        // closed eye is under `relativeOpenness` of the shopper's median openness.
        if selfieOpenness.count >= ViewController.relativeBaselineMin {
            let usual = median(Array(selfieOpenness.values))
            eyeBaseline = usual
            eyeDropped = matchedIds.filter { selfieOpenness[$0].map { $0 < ViewController.relativeOpenness * usual } ?? false }
            if !eyeDropped.isEmpty { withdraw(eyeDropped, gate: "eyes under usual") }
        }

        // Relative blur gate: withdraws a close selfie
        // whose face detail is under `relativeBlurShare` of the shopper's median.
        let detailShown = matchedIds.compactMap { id in selfieDetail[id].map { (id: id, detail: $0) } }
        if detailShown.count >= ViewController.relativeBlurMin {
            let usual = median(detailShown.map(\.detail))
            blurBaseline = usual
            blurShown = detailShown
            blurDropped = detailShown.filter { $0.detail < ViewController.relativeBlurShare * usual }.map(\.id)
            if !blurDropped.isEmpty { withdraw(blurDropped, gate: "blurred against usual") }
        }

        // Gap rule: matches at or past the cut are withdrawn.
        // With no gap found, a weak reference falls back to `weakReferenceCut`.
        var decidedCut = ViewController.gapCut(distances: scoredDistances)
        if decidedCut == nil,
           let farthest = matchedIds.compactMap({ matchScores[$0]?.distance }).max(), farthest >= ViewController.weakReferenceReach {
            decidedCut = ViewController.weakReferenceCut
            weakCut = true
        }
        // The own-photo keep. A face's nearest
        // distance to the sure matches, nil when it has none to compare.
        let sureMatches = nearFaces.filter { $0.distance < ViewController.ownPhotoCore && matchedIds.contains($0.id) }
        func nearestOwn(_ id: String) -> Float? {
            guard let face = nearFaces.first(where: { $0.id == id }) else { return nil }
            return sureMatches.filter { $0.id != id }.map { FaceRecognizer.distance(face.vector, $0.vector) }.min()
        }
        if let cut = decidedCut {
            gapCut = cut
            gapDropped = matchedIds.filter { (matchScores[$0]?.distance ?? 0) >= cut }
            ownKept = gapDropped.filter { (nearestOwn($0) ?? .infinity) < ViewController.ownPhotoKeepLimit }
            let keptSet = Set(ownKept)
            gapDropped.removeAll { keptSet.contains($0) }
            withdraw(gapDropped)
        }

        // The shopper's own gaze resting point.
        if ViewController.gazeCurve != nil {
            let shownSelfies = matchedIds.filter { selfieScores[$0] != nil }
            let offsets = shownSelfies.compactMap { ViewController.gazeOffset(selfieScores[$0]?.expression, rest: (0, 0)) }
            gazeSelfies = offsets.count
            if offsets.count >= ViewController.gazeRestLibraryMin {
                let middle = (yaw: median(offsets.map(\.side)), pitch: median(offsets.map(\.vert)))
                if abs(middle.yaw - ViewController.gazeRest.yaw) <= ViewController.gazeRestMaxShift, abs(middle.pitch - ViewController.gazeRest.pitch) <= ViewController.gazeRestMaxShift {
                    libraryRest = middle
                    var selfieAssets: [String: PHAsset] = [:]
                    PHAsset.fetchAssets(withLocalIdentifiers: shownSelfies, options: nil).enumerateObjects { asset, _, _ in selfieAssets[asset.localIdentifier] = asset }
                    for id in shownSelfies {
                        guard let old = selfieScores[id], let new = old.regazed(rest: middle), let asset = selfieAssets[id],
                              let entry = matchScores[id], abs(new.value - old.value) > 0.0005 || new.tier != old.tier else { continue }
                        let fields = ViewController.orderFields(asset: asset, type: .selfie, score: new)
                        matchScores[id] = (entry.distance, entry.type, new.value, new.breakdown.merging(fields) { _, new in new })
                        selfieScores[id] = new
                        gazeRescored.append(id)
                    }
                }
            }
        }

        // The frown against the shopper's own brows. After the gaze
        // rest point, so a selfie rescored there is rescored from its new values.
        let shownSelfies = matchedIds.filter { selfieScores[$0] != nil }
        let close = shownSelfies.compactMap { id -> Float? in
            guard let score = selfieScores[id], let cm = score.cameraCm, cm <= ViewController.frownBaselineMaxCm else { return nil }
            return score.expression?.browDown
        }
        frownSelfies = close.count
        if close.count >= ViewController.frownBaselineMin {
            let usual = median(close)
            let line = min(max(ViewController.frownLimit, usual + ViewController.frownOverUsual), ViewController.frownCeiling)
            frownBaseline = usual
            frownLine = line
            var selfieAssets: [String: PHAsset] = [:]
            PHAsset.fetchAssets(withLocalIdentifiers: shownSelfies, options: nil).enumerateObjects { asset, _, _ in selfieAssets[asset.localIdentifier] = asset }
            for id in shownSelfies {
                guard let old = selfieScores[id], let new = old.refrowned(line: line), let asset = selfieAssets[id],
                      let entry = matchScores[id], abs(new.value - old.value) > 0.0005 || new.tier != old.tier else { continue }
                let fields = ViewController.orderFields(asset: asset, type: .selfie, score: new)
                matchScores[id] = (entry.distance, entry.type, new.value, new.breakdown.merging(fields) { _, new in new })
                selfieScores[id] = new
                frownRescored.append(id)
            }
        }
    }

    // MARK: - Scan report

    /// Why each withdrawn match went, with its reading against the line.
    private func droppedWhy() -> [String: String] {
        var why: [String: String] = [:]
        for id in gapDropped { why[id] = String(format: "gap cut, d %.3f", matchScores[id]?.distance ?? 0) }
        for id in eyeDropped { why[id] = String(format: "eyes under usual, %.2f× (line %.2f×)", (selfieOpenness[id] ?? 0) / max(eyeBaseline ?? 1, 0.001), ViewController.relativeOpenness) }
        for id in blurDropped { why[id] = String(format: "blurred against usual, %.2f× (line %.2f×)", (selfieDetail[id] ?? 0) / max(blurBaseline ?? 1, 0.001), ViewController.relativeBlurShare) }
        return why
    }

    /// The per-photo trail for the report: every photo the scan looked at, with its outcome,
    /// the readings behind it and its filename in the Photos app (IMG_1234.jpg), so a photo
    /// the shopper expected can be found and explained. Withdrawn matches say why.
    /// Test builds only; empty otherwise.
    private func reportTrail() -> [[String: Any]] {
        guard tracing else { return [] }
        let why = droppedWhy()
        for (id, reason) in why where trail[id] != nil {
            trail[id]?["outcome"] = "withdrawn"
            trail[id]?["why"] = reason
        }
        let ids = Array(trail.keys)
        var files: [String: String] = [:]
        PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil).enumerateObjects { asset, _, _ in
            if let name = PHAssetResource.assetResources(for: asset).first?.originalFilename { files[asset.localIdentifier] = name }
        }
        return ids.sorted { (trail[$0]?["taken"] as? String ?? "") > (trail[$1]?["taken"] as? String ?? "") }.map { id in
            var entry = trail[id] ?? [:]
            entry["id"] = ScanReport.short(id)
            if let name = files[id] { entry["file"] = name }
            return entry
        }
    }

    /// The end-of-scan checks: each one's usual value, its line, and what it withdrew or changed.
    private func reportChecks() -> [String: Any] {
        let short = ScanReport.short
        var checks: [String: Any] = [:]
        if let usual = eyeBaseline {
            checks["eyes"] = ["usual": twoPlaces(usual), "selfies": selfieOpenness.count,
                              "line": twoPlaces(ViewController.relativeOpenness), "withdrawn": eyeDropped.map(short)]
        }
        if let usual = blurBaseline {
            let lowest = blurShown.sorted { $0.detail < $1.detail }.prefix(4)
                .map { ["id": short($0.id), "ratio": twoPlaces($0.detail / max(usual, 0.001))] as [String: Any] }
            checks["blur"] = ["usual": twoPlaces(usual), "closeSelfies": blurShown.count,
                              "line": twoPlaces(ViewController.relativeBlurShare), "withdrawn": blurDropped.map(short), "lowest": lowest]
        }
        if let rest = libraryRest {
            let rescored = gazeRescored.map { id -> [String: Any] in
                ["id": short(id), "score": twoPlaces(matchScores[id]?.score ?? 0), "tier": matchScores[id]?.breakdown?["tier"] as? String ?? ""]
            }
            checks["gazeRest"] = ["yaw": twoPlaces(rest.yaw), "pitch": twoPlaces(rest.pitch), "selfies": gazeSelfies,
                                  "default": [twoPlaces(ViewController.gazeRest.yaw), twoPlaces(ViewController.gazeRest.pitch)],
                                  "rescored": rescored]
        }
        if let usual = frownBaseline, let line = frownLine {
            let rescored = frownRescored.map { id -> [String: Any] in
                ["id": short(id), "score": twoPlaces(matchScores[id]?.score ?? 0), "tier": matchScores[id]?.breakdown?["tier"] as? String ?? ""]
            }
            checks["frown"] = ["usual": twoPlaces(usual), "line": twoPlaces(line), "closeSelfies": frownSelfies, "rescored": rescored]
        }
        return checks
    }

    // MARK: - Results and summary

    /// The final list, the console summary and the last messages to the page: the
    /// rescored and held-back matches, then `onGalleryScanComplete`.
    private func finishScan(elapsed: TimeInterval, rate: Double, cloudWaited: TimeInterval) {
        // Session rescue — see `sessionRescueEnabled`: a side just past the cut joins the matches
        // when a sure match from the same minutes, in the same clothes, is among them. Sent with
        // the held-back matches, so nothing on screen moves.
        if ViewController.sessionRescueEnabled, !rescueCandidates.isEmpty {
            var takenAt: [String: Date] = [:]
            PHAsset.fetchAssets(withLocalIdentifiers: matchedIds, options: nil).enumerateObjects { asset, _, _ in
                if let date = asset.creationDate { takenAt[asset.localIdentifier] = date }
            }
            for candidate in rescueCandidates {
                let id = candidate.asset.localIdentifier
                guard let when = candidate.asset.creationDate, !matchedIds.contains(id) else { continue }
                let anchor = matchedIds.first { other in
                    guard let score = matchScores[other], score.distance <= ViewController.sessionRescueAnchorDistance,
                          let date = takenAt[other], abs(date.timeIntervalSince(when)) <= ViewController.sessionRescueWindowSeconds
                    else { return false }
                    return ViewController.sameOutfit(candidate.museScore.body?.outfit, anchor: score.breakdown?["outfit"] as? [String: [Double]])
                }
                // No session anchor: the nearest face among the scan's own matches — see `matchedFaceRescueEnabled`.
                var faceRescue: (id: String, distance: Float)?
                if anchor == nil, ViewController.matchedFaceRescueEnabled, let vector = candidate.vector {
                    faceRescue = nearFaces.filter { matchedIds.contains($0.id) && $0.distance < ViewController.matchThreshold }
                        .map { (id: $0.id, distance: FaceRecognizer.distance(vector, $0.vector)) }
                        .filter { $0.distance < ViewController.matchedFaceRescueDistance }
                        .min { $0.distance < $1.distance }
                }
                guard let anchor = anchor ?? faceRescue?.id else { continue }
                if hiddenAtSizing(candidate.asset) { continue }
                let why = faceRescue.map { String(format: "matched-face rescue: face %.2f to the selfie, %.2f to a matched photo", candidate.distance, $0.distance) }
                    ?? "session rescue: face \(String(format: "%.2f", candidate.distance)) over the cut, a match within \(Int(ViewController.sessionRescueWindowSeconds)) s in the same outfit"
                note(candidate.asset, "matched", ["rescuedBy": String(anchor.prefix(8)), "why": why])
                matchedIds.append(id); heldIds.append(id)
                let orderFields = ViewController.orderFields(asset: candidate.asset, type: candidate.type, score: candidate.museScore)
                matchScores[id] = (candidate.distance, candidate.type, candidate.museScore.value, candidate.museScore.breakdown.merging(orderFields) { _, new in new })
                dupGroups[id] = id
                ScanAnalysisStore.store(ScanAnalysis(type: candidate.type, body: candidate.body, crop: candidate.crop), id: id)
                found[candidate.type, default: 0] += 1
                typeCounts.add(candidate.type)
                noMatch -= 1
                if faceRescue != nil { matchedFaceRescued += 1 } else { sessionRescued += 1 }
            }
            rescueCandidates.removeAll()
        }

        // The streamed order: newest first, iCloud matches after the local pass, then
        // the held-back matches, so nothing on screen moves when the scan ends.
        let heldSet = Set(heldIds)
        let ordered = matchedIds.filter { !heldSet.contains($0) } + matchedIds.filter { heldSet.contains($0) }

        // Capture dates of the final matches, for the scan summary. The scan runs
        // newest first, so "first" is the newest match and "last" the oldest.
        var matchedDates: [Date] = []
        PHAsset.fetchAssets(withLocalIdentifiers: matchedIds, options: nil).enumerateObjects { asset, _, _ in
            if let date = asset.creationDate { matchedDates.append(date) }
        }
        let matchedFirstDate = ViewController.captureDay(matchedDates.max())
        let matchedLastDate = ViewController.captureDay(matchedDates.min())

        let trailEntries = reportTrail()

        DispatchQueue.main.async { [self] in
            guard controller?.scanGeneration == generation else { return }


            let summaryFields = summary(elapsed: elapsed, rate: rate, cloudWaited: cloudWaited,
                                        matchedFirstDate: matchedFirstDate, matchedLastDate: matchedLastDate)

            // Selfies rescored with the shopper's own gaze resting point are sent again
            // with `rescored` so the page takes the new values; then the held-back
            // matches, now that the cut is known (already rescored).
            func storedPayload(_ id: String, _ score: MatchScore, rescored: Bool) -> [String: Any] {
                Self.matchPayload(id: id, type: score.type, isFullBody: ScanAnalysisStore.analysis(for: id)?.body.isHeadToToe ?? true,
                                  kneeUp: ScanAnalysisStore.analysis(for: id)?.body.kneeUp ?? false,
                                  cropped: ScanAnalysisStore.analysis(for: id)?.crop != nil,
                                  distance: score.distance, dupGroup: dupGroups[id] ?? id, rescored: rescored,
                                  done: total + cloudSettled, total: total + cloudQueued, score: score.score, fields: score.breakdown)
            }
            let shownSet = Set(ordered)
            // Rescored by the gaze rest point, the frown line, or both: sent once.
            let rescoredIds = gazeRescored + frownRescored.filter { !gazeRescored.contains($0) }
            for id in rescoredIds where !heldSet.contains(id) && shownSet.contains(id) {
                guard let score = matchScores[id] else { continue }
                controller?.sendToWeb(["type": "onGalleryMatchFound", "payload": storedPayload(id, score, rescored: true)])
            }
            for id in ordered where heldSet.contains(id) {
                guard let score = matchScores[id] else { continue }
                controller?.sendToWeb(["type": "onGalleryMatchFound", "payload": storedPayload(id, score, rescored: false)])
            }

            if ScanReport.url != nil { controller?.scanReport.endOfScan(droppedWhy: droppedWhy(), checks: reportChecks().merging(timingChecks()) { _, new in new }, trail: trailEntries) }
            controller?.sendToWeb(["type": "onGalleryScanComplete",
                                   "payload": ["assetIds": ordered,
                                               // Matches the page may already show that an
                                               // end-of-scan gate withdrew.
                                               "dropped": gapDropped + eyeDropped + blurDropped,
                                               "limited": controller?.isLimitedAccess ?? false,
                                               "access": controller?.photoAccessPayload ?? [:],
                                               // What the scan could not look at, for
                                               // analytics — the page shows none of it.
                                               "skipped": ["inCloud": cloudOnly,
                                                           "cloudSelfies": cloudSelfieCandidates,
                                                           "cloudFullLength": cloudFullCandidates,
                                                           "cloudDownloaded": cloudDownloaded,
                                                           "cloudLeft": cloudLeft + (ViewController.scanCapCountsAsCloudLeft ? libraryLeft : 0),
                                                           "photosLeft": libraryLeft,
                                                           "noImage": noImage],
                                               "summary": summaryFields]])
        }
    }

    /// The console summary as numbers, for analytics. Main queue: it reads the controller.
    private func summary(elapsed: TimeInterval, rate: Double, cloudWaited: TimeInterval,
                         matchedFirstDate: String?, matchedLastDate: String?) -> [String: Any] {
        // Counts only: no ids, no images. Built up front because the literal is too large inline.
        var summary: [String: Any] = [:]
        summary["examined"] = examined
        summary["total"] = total
        summary["monthsBack"] = monthsBack
        summary["limited"] = controller?.isLimitedAccess ?? false
        summary["photoAccess"] = controller?.photoAccess ?? "full"
        summary["photoAccessPrompted"] = controller?.photoAccessPrompted ?? false
        summary["pickMoreOpened"] = controller?.pickMoreOpened ?? 0
        summary["pickMoreBlocked"] = controller?.pickMoreBlocked ?? 0
        summary["noImage"] = noImage
        summary["skippedShape"] = skippedShape
        summary["earlyNoMatch"] = earlyNoMatch
        summary["stageMs"] = (controller?.stageMs ?? [:]).mapValues { Int($0) }
        summary["localCopies"] = localCopies
        summary["noFace"] = noFace
        summary["faceRetried"] = faceRetried
        summary["faceRetryFound"] = faceRetryFound
        summary["faceRetryMatched"] = faceRetryMatched
        summary["group"] = groupSkipped
        summary["groupRescued"] = groupRescued
        summary["sameShopper"] = sameShopper
        summary["otherPeople"] = otherPeople
        summary["animals"] = animals
        summary["faceTooSmall"] = tooSmall
        summary["notFullBody"] = notFullBody
        summary["bodyRetried"] = bodyRetried
        summary["bodyRescued"] = bodyRescued
        summary["noMatch"] = noMatch
        summary["closestNoMatch"] = closestNoMatch
        summary["nearMisses"] = nearMisses
        summary["gapCut"] = gapCut
        summary["sessionRescued"] = sessionRescued
        summary["matchedFaceRescued"] = matchedFaceRescued
        summary["weakCut"] = weakCut
        summary["gapDropped"] = gapDropped.count
        summary["ownKept"] = ownKept.count
        summary["gapHeld"] = heldIds.count
        if let rest = libraryRest {
            summary["gazeRestYaw"] = twoPlaces(rest.yaw)
            summary["gazeRestPitch"] = twoPlaces(rest.pitch)
        }
        summary["gazeRescored"] = gazeRescored.count
        summary["frownBaseline"] = frownBaseline
        summary["frownLine"] = frownLine
        summary["frownRescored"] = frownRescored.count
        summary["blurDropped"] = blurDropped.count
        summary["blurBaseline"] = blurBaseline
        summary["sensitive"] = sensitiveSkipped
        summary["unusableFace"] = unusableFace
        // Per-gate counts, the eye gate's baseline and withdrawals, and the
        // cover and focal-length facts.
        if !unusableGates.isEmpty { summary["unusableGates"] = unusableGates }
        summary["eyeDropped"] = eyeDropped.count
        summary["eyeBaseline"] = eyeBaseline
        summary["coverHints"] = coverHints
        summary["focalAssumed"] = focalAssumed
        summary["coverRead"] = coverRead
        if !coverFacts.isEmpty { summary["coverFacts"] = coverFacts }
        summary["duplicates"] = duplicates
        summary["tooLarge"] = tooLargeSkipped
        summary["noOriginal"] = noOriginal
        summary["matched"] = matchedIds.count
        summary["matchedSelfie"] = found[.selfie, default: 0]
        summary["matchedFront"] = found[.front, default: 0]
        summary["matchedSide"] = found[.side, default: 0]
        summary["matchedThreeQuarter"] = found[.threeQuarter, default: 0]
        // Matched selfies under the eye-spacing floor.
        summary["selfieSmallEyes"] = selfieSmallEyes
        // Matches lowered for a tilted head; originals sized by pixel count because
        // sizing was too slow; how many iCloud downloads run at once.
        summary["tilted"] = tiltedMatches
        summary["sizedByPixels"] = sizedByPixels
        summary["cloudParallel"] = ViewController.cloudOnMobile ? ViewController.cloudParallelMobile : ViewController.cloudParallel
        summary["model"] = ViewController.faceModel.rawValue
        summary["cutoff"] = ViewController.matchThreshold
        summary["frames"] = controller?.lastReferenceFrames ?? 1
        summary["chosenFrame"] = (controller?.lastReferenceIndex ?? 0) + 1
        summary["referenceQuality"] = controller?.lastReferenceQuality
        summary["blendedFrames"] = controller?.lastReferenceBlended ?? 1
        // Per-frame quality (-1 when none was measured), and how the blend sat.
        summary["frameQualities"] = (controller?.lastReferenceQualities ?? []).map { $0 ?? -1 }
        summary["blendSpread"] = controller?.lastReferenceSpread
        summary["blendShift"] = controller?.lastReferenceShift
        summary["elapsedMs"] = Int(elapsed * 1000)
        summary["memoryPeakMB"] = max(memoryPeak, ViewController.residentMB())
        // Where the time went: the local pass, the checks on photos in each pass, the
        // time spent waiting on iCloud alone, the store write. And the phone's state.
        summary["localPassMs"] = localPassMs
        summary["localJudgeMs"] = localJudgeMs
        summary["cloudJudgeMs"] = cloudJudgeMs
        summary["cloudWaitOnlyMs"] = cloudWaitOnlyMs
        summary["storeSaveMs"] = storeSaveMs
        summary["memoryAtStartMB"] = memoryAtStartMB
        summary["memoryAtCloudStartMB"] = memoryAtCloudStartMB
        summary["memoryAtEndMB"] = ViewController.residentMB()
        summary["footprintAtEndMB"] = ViewController.footprintMB()
        summary["availableAtEndMB"] = ViewController.availableMB()
        summary["cloudParkedPeakMB"] = cloudParkedPeakMB
        summary["memoryWarnings"] = memoryWarnings
        summary["physicalMemoryMB"] = Int(ProcessInfo.processInfo.physicalMemory / 1_048_576)
        summary["thermalState"] = Self.thermalName(ProcessInfo.processInfo.thermalState.rawValue)
        summary["thermalPeak"] = Self.thermalName(max(thermalPeak, ProcessInfo.processInfo.thermalState.rawValue))
        summary["lowPowerMode"] = ProcessInfo.processInfo.isLowPowerModeEnabled
        summary["activeProcessors"] = ProcessInfo.processInfo.activeProcessorCount
        summary["freeDiskMB"] = Self.freeDiskMB()
        summary["photosPerSecond"] = Int(rate)
        summary["inCloud"] = cloudOnly
        summary["cloudSelfies"] = cloudSelfieCandidates
        summary["cloudFullLength"] = cloudFullCandidates
        summary["cloudOnMobile"] = ViewController.cloudOnMobile
        summary["networkType"] = ViewController.networkType
        summary["cloudPreviewOut"] = cloudPreviewOut
        if !cloudThumbnailOut.isEmpty { summary["cloudThumbnailOut"] = cloudThumbnailOut }
        summary["cloudLargerDownloads"] = controller?.cloudLargerDownloads ?? 0
        summary["cloudLargerSkipped"] = controller?.cloudLargerSkipped ?? 0
        summary["cloudLargerPhoneCopy"] = controller?.cloudLargerPhoneCopy ?? 0
        summary["cloudDownloaded"] = cloudDownloaded
        summary["cloudFailed"] = cloudFailed
        // Why they failed: diskFull (Photos refuses to download on a nearly
        // full phone), timedOut, other. Left out when nothing failed.
        if !cloudFailures.isEmpty { summary["cloudFailures"] = cloudFailures }
        summary["cloudLeft"] = cloudLeft
        summary["cloudDeferred"] = cloudDeferredCount
        summary["cloudDeferredStarted"] = cloudDeferredStarted
        summary["cloudSlowLink"] = cloudSlowLink
        if cloudSlowLink { summary["cloudSlowLinkAtMs"] = cloudSlowAt.value }
        summary["cloudReplayed"] = cloudReplayed
        summary["furtherPass"] = furtherPass
        summary["libraryLeft"] = libraryLeft
        summary["cloudFrontsSkipped"] = cloudFrontsSkipped
        if !cloudPreviewLooks.isEmpty { summary["cloudPreviewLooks"] = cloudPreviewLooks }
        summary["cloudWaitMs"] = Int(cloudWaited * 1000)
        // The store — see `ScanStore`: photos counted without a load,
        // iCloud candidates skipped, records written, records held.
        if let store {
            summary["storeDecided"] = storeDecided
            summary["storeCloudSkipped"] = storeCloudSkipped
            summary["storeWritten"] = store.written
            summary["storeRecords"] = store.count
        }
        summary["cloudFirstDownloadedDate"] = cloudFirstDownloaded?.day
        summary["cloudFirstDownloadedAtMs"] = cloudFirstDownloaded?.atMs
        summary["cloudLastDownloadedDate"] = cloudLastDownloaded?.day
        summary["cloudLastDownloadedAtMs"] = cloudLastDownloaded?.atMs
        summary["matchedFirstDate"] = matchedFirstDate
        summary["matchedLastDate"] = matchedLastDate
        return summary
    }
}


/// The last scan's matches for one email, replayed by a later scan without a download when
/// the store's face vectors still match the selfie — see `cloudReplayMatches`. Kept across
/// resets and new selfies; cleared when the email changes.
enum ReplayStore {
    struct Match { let score: LibraryScan.MatchScore; let dupGroup: String; let analysis: ScanAnalysis? }
    private static var email = ""
    private static var matches: [String: Match] = [:]
    private static let lock = NSLock()
    static func begin(email: String) { lock.lock(); defer { lock.unlock() }; if email != Self.email { Self.email = email; matches = [:] } }
    static func replace(with new: [String: Match]) { lock.lock(); matches = new; lock.unlock() }
    static func match(for id: String) -> Match? { lock.lock(); defer { lock.unlock() }; return matches[id] }
}
