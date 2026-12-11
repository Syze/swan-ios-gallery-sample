//
//  PhotoVirtualTryOnViewController.swift
//  HMTargetApp
//
//  Created by Pundir Payaswini (Tech: Digital Discovery & Engagement Area) on 2026-09-24.
//  Copyright © 2026 H&M. All rights reserved.
//
//  INSTRUMENTED COPY (Swan client mimic). Identical to ../Verbatim/ except for logging:   // MIMIC
//  every added line ends in `// MIMIC`. No threshold, gate or message is changed.          // MIMIC

// import FabricResources   (H&M internal; stand-in in ClientMimic/Shared/HMShims.swift)
// import HMAssets          (H&M internal; stand-in in ClientMimic/Shared/HMShims.swift)
// import Log               (H&M internal; stand-in in ClientMimic/Shared/HMShims.swift)
import Photos
import PhotosUI
import SensitiveContentAnalysis
import UIKit
import Vision
import WebKit

// swiftlint:disable multiline_literal_brackets

final class PhotoVirtualTryOnViewController: UIViewController {

    struct Configuration {
        let sdkURL: URL
        let userEmail: String
        let shopDomain: String
        let gender: String?
        let sessionToken: String
        let heightInCm: Int?
        let monthsBack: Int
        let theme: [String: Any]?

        init(
            sdkURL: URL,
            userEmail: String,
            shopDomain: String,
            gender: String?,
            sessionToken: String,
            heightInCm: Int? = nil,
            monthsBack: Int = 6,
            theme: [String: Any]? = nil
        ) {
            self.sdkURL = sdkURL
            self.userEmail = userEmail
            self.shopDomain = shopDomain
            self.gender = gender
            self.sessionToken = sessionToken
            self.heightInCm = heightInCm
            self.monthsBack = min(max(monthsBack, 1), 6)
            self.theme = theme
        }
    }

    typealias ComponentCallback = (_ name: String, _ payload: [String: Any]) -> Void

    static let bridgeName = "swanBridge"
    private static let navigationTitle = "Virtual Try-On"

    private let integrationConfiguration: Configuration
    private var selectedGender: String?
    var onComponentCallback: ComponentCallback?

    private var sdkURL: URL { integrationConfiguration.sdkURL }

    init(configuration: Configuration) {
        integrationConfiguration = configuration
        selectedGender = configuration.gender
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    static let photoScheme = "swan-photo"
    let photoSchemeHandler = PhotoSchemeHandler()

    var webView: WKWebView!
    var webReadyWatchdog: DispatchWorkItem?
    var isLimitedAccess = false
    var referencePrint: VNFeaturePrintObservation?
    var referencePrintMirrored: VNFeaturePrintObservation?
    var referenceScales: [ScaledReference] = []

    var lastReferenceWidth = 0
    var scanGeneration = 0
    var processReloads = 0
    static let maxProcessReloads = 3
    var debugDumpCrops = false
    var debugCropsSaved = 0
    static let debugCropLimit = 12

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .fdsColor(.fdsBackgroundDefault)
        configureNavigationBar()
        setupWebView()
        webView.load(URLRequest(url: sdkURL))
        startWebReadyWatchdog()
    }

    deinit {
        webView?.configuration.userContentController
            .removeScriptMessageHandler(forName: Self.bridgeName)
        webReadyWatchdog?.cancel()
    }

    private func configureNavigationBar() {
        title = Self.navigationTitle
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: .dsIcon(.close, size: .small),
            style: .plain,
            target: self,
            action: #selector(close)
        )
    }

    @objc private func close() {
        dismiss(animated: true)
    }

    // MARK: - Setup

    func setupWebView() {
        let contentController = WKUserContentController()
        contentController.add(BridgeProxy(target: self), name: Self.bridgeName)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.setURLSchemeHandler(photoSchemeHandler, forURLScheme: Self.photoScheme)

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)

        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    func startWebReadyWatchdog() {
        let work = DispatchWorkItem {}
        webReadyWatchdog = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: work)
    }

    // MARK: - Sending to web

    func sendToWeb(_ payload: [String: Any]) {
        mimicLogOutgoing(payload) // MIMIC
        webView.callAsyncJavaScript(
            "window.postMessage(payload, window.location.origin);",
            arguments: ["payload": payload],
            in: nil,
            in: .page
        ) { result in
            if case .failure(let error) = result {
                Log.log(category: .pdp,
                        message: "Virtual try on Photo send to web failure: \(error)")
            }
        }
    }

    func renderGalleryPick(gender: String?) {
        var userDetails: [String: Any] = [
            "email": integrationConfiguration.userEmail,
            "shopDomain": integrationConfiguration.shopDomain
        ]
        if let gender {
            userDetails["gender"] = gender
        }
        if let height = integrationConfiguration.heightInCm {
            userDetails["heightInCm"] = height
        }

        var props: [String: Any] = [
            "userDetails": userDetails,
            "token": integrationConfiguration.sessionToken,
            "monthsBack": integrationConfiguration.monthsBack
        ]
        if let theme = integrationConfiguration.theme {
            props["config"] = theme
        }

        sendToWeb([
            "type": "RENDER_COMPONENT",
            "componentName": "GalleryPick",
            "props": props
        ])
    }
}

enum PhotoType: String {
    case front
    case side
    case selfie
    case unknown
}

struct ScaledReference {
    let sourceWidth: CGFloat
    let print: VNFeaturePrintObservation
    let mirrored: VNFeaturePrintObservation?
}

// MARK: - Receiving from web

extension PhotoVirtualTryOnViewController: WKScriptMessageHandler {

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        let body: [String: Any]?
        switch message.body {
        case let string as String:
            body = (try? JSONSerialization.jsonObject(with: Data(string.utf8))) as? [String: Any]
        case let dictionary as [String: Any]:
            body = dictionary
        default:
            return
        }

        guard let payload = body, let type = payload["type"] as? String else {
            return
        }
        if type != "WEB_LOG" { mimicLog("← \(type)") } // MIMIC

        switch type {
        case "WEB_READY":
            webReadyWatchdog?.cancel()
            CaptureStore.removeAll()
            resetScanState()
            renderGalleryPick(gender: selectedGender)

        case "GALLERY_SCAN_START":
            let filters = payload["payload"] as? [String: Any] ?? [:]
            var loggable = filters
            if let reference = loggable["referenceImage"] as? String {
                loggable["referenceImage"] = "<base64, \(reference.count) chars>"
            }
            if let frames = loggable["referenceImages"] as? [String] { loggable["referenceImages"] = "<\(frames.count) frames, ignored by this controller>" } // MIMIC
            mimicLog("scan start payload: \(loggable)") // MIMIC
            startGalleryScan(monthsBack: filters["monthsBack"] as? Int ?? 6,
                             referenceImage: filters["referenceImage"] as? String)

        case "GALLERY_THUMBNAILS":
            let thumbId = (payload["payload"] as? [String: Any])?["assetId"] as? String ?? ""
            sendThumbnail(for: thumbId)

        case "GALLERY_FULL_IMAGE":
            let assetId = (payload["payload"] as? [String: Any])?["assetId"] as? String ?? ""
            sendFullImage(id: assetId)

        case "OPEN_SETTINGS":
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }

        case "GALLERY_PICK_MORE":
            PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: self) { [weak self] added in
                guard let self, !added.isEmpty else {
                    return
                }
                sendToWeb([
                    "type": "onGalleryPickedMore",
                    "payload": ["added": added.count]
                ])
            }

        case "WEB_LOG":
            break

        case "GALLERY_RESET":
            // The web layer starts a scan, or abandons the flow. Either way nothing
            // from the previous run should survive into the next one.
            resetScanState()

        case "GALLERY_ANALYSE_PHOTO":
            // Sent when the user selects a photo. See analysePhoto(id:).
            let photoId = (payload["payload"] as? [String: Any])?["assetId"] as? String ?? ""
            analysePhoto(id: photoId)

        case "GALLERY_CAPTURE_PHOTO":
            let capture = payload["payload"] as? [String: Any] ?? [:]
            let captureId = capture["id"] as? String ?? ""
            let captureURI = capture["dataURI"] as? String ?? ""
            storeCapture(id: captureId, dataURI: captureURI)

        case "GALLERY_CLEAR_CAPTURES":
            CaptureStore.removeAll()

        case "SCHEME_TEST_RESULT":
            let ok = (payload["payload"] as? [String: Any])?["ok"] as? Bool ?? false
            mimicLog("photo scheme test: ok=\(ok)") // MIMIC

        case "COMPONENT_CALLBACK":
            let name = payload["callbackName"] as? String ?? "?"
            let result = payload["payload"] as? [String: Any] ?? [:]

            if let gender = VirtualTryOnConfiguration.normalizedGender(
                result["gender"] as? String
            ) {
                selectedGender = gender
            }

            onComponentCallback?(name, result)

        default:
            mimicLog("⚠️ UNHANDLED message type from page: \(type) payload keys=\((payload["payload"] as? [String: Any])?.keys.sorted() ?? [])") // MIMIC
            break
        }
    }
}

// MARK: - Camera

extension PhotoVirtualTryOnViewController: WKUIDelegate {

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        mimicLog("camera permission request: type=\(type.rawValue) origin=\(origin.host) → \(type == .camera && origin.host == sdkURL.host ? "grant" : "DENY")") // MIMIC
        guard type == .camera, origin.host == sdkURL.host else {
            decisionHandler(.deny)
            return
        }
        decisionHandler(.grant)
    }
}

// MARK: - Load failures

extension PhotoVirtualTryOnViewController: WKNavigationDelegate {

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        mimicLog("⚠️ WebContent process terminated (reload \(processReloads + 1) of \(Self.maxProcessReloads))") // MIMIC
        guard processReloads < Self.maxProcessReloads else {
            return
        }

        processReloads += 1
        startWebReadyWatchdog()
        webView.reload()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        mimicLog("⚠️ page failed to load: \(error)") // MIMIC
        webReadyWatchdog?.cancel()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        mimicLog("⚠️ page navigation failed: \(error)") // MIMIC
        webReadyWatchdog?.cancel()
    }
}

// MARK: - Gallery scan

extension PhotoVirtualTryOnViewController {
    static let matchThreshold: Float = 0.78
    static let requireSingleFace = true
    static let minFacePixels: CGFloat = 120
    static let requireFullBody = true
    static let selfieFaceRatio: CGFloat = 0.15
    static let sideYawThreshold = 0.25

    static let minLowerBodyJoints = 2
    static let bodyJointConfidence: Float = 0.3

    /// Builds the reference face print, then asks for photo access.
    ///
    /// All of it off the main thread. Run inline it blocked long enough to stall
    /// the WebView's compositor, so React's progress screen never painted and the
    /// last camera frame stayed frozen on display.
    func startGalleryScan(monthsBack: Int, referenceImage: String?) {
        // Fail fast. Without a usable reference every photo is compared against
        // nothing and the scan reports a confident zero, which looks like the
        // feature is broken rather than the selfie being bad.
        guard let reference = referenceImage else {
            mimicLog("✗ scan aborted: no referenceImage in GALLERY_SCAN_START") // MIMIC
            sendToWeb(["type": "onGalleryScanComplete",
                       "payload": ["assetIds": [], "error": "no-reference"]])
            return
        }

        resetScanState()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            guard let selfie = Self.image(fromDataURI: reference) else {
                self.mimicLog("✗ scan aborted: referenceImage did not decode") // MIMIC
                DispatchQueue.main.async {
                    self.sendToWeb(["type": "onGalleryScanComplete",
                                    "payload": ["assetIds": [], "error": "no-reference"]])
                }
                return
            }

            guard let croppedSelfie = self.croppedFace(from: selfie),
                  let croppedCG = croppedSelfie.cgImage,
                  let print0 = self.facePrint(fromFace: croppedCG) else {
                self.mimicLog("✗ scan aborted: no face found in the selfie") // MIMIC
                DispatchQueue.main.async {
                    self.sendToWeb(["type": "onGalleryScanComplete",
                                    "payload": ["assetIds": [], "error": "no-face-in-selfie"]])
                }
                return
            }
            self.referencePrint = print0
            self.referencePrintMirrored = self.mirrored(croppedSelfie)
                .flatMap { $0.cgImage }
                .flatMap { self.facePrint(fromFace: $0) }
            self.buildReferenceScales(from: croppedSelfie)

            // A crop under ~80px means the reference is weak and every distance
            // below is measured against mush.
            let selfiePx = selfie.cgImage.map { "\($0.width)x\($0.height)" } ?? "?"
            let cropPx = "\(croppedCG.width)x\(croppedCG.height)"
            let ladder = self.referenceScales.map { String(Int($0.sourceWidth)) }.joined(separator: "/")
            self.mimicLog("reference: selfie \(selfiePx) (\(Self.orientationName(selfie.imageOrientation))), face crop \(cropPx), mirrored print \(self.referencePrintMirrored != nil ? "yes" : "NO"), scale ladder \(ladder) (\(self.referenceScales.count) of \(Self.referenceScaleWidths.count) built)") // MIMIC

            self.saveDebugImage(selfie, name: "00-selfie")
            self.saveDebugImage(croppedSelfie, name: "00-reference-crop")

            DispatchQueue.main.async { self.requestAccessAndScan(monthsBack: monthsBack) }
        }
    }

    private func requestAccessAndScan(monthsBack: Int) {
        // .readWrite despite never writing: PHAccessLevel offers only .addOnly
        // (write-only) and .readWrite, so this is the only level that grants reads.
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.mimicLog("photo access: \(Self.mimicAccessName(status))") // MIMIC
                switch status {
                case .authorized:
                    self.isLimitedAccess = false
                    self.scanAssets(monthsBack: monthsBack)
                case .limited:
                    // The user shared only a hand-picked subset, so the fetch below
                    // sees just those. A small result count is expected, not a bug.
                    self.isLimitedAccess = true
                    self.scanAssets(monthsBack: monthsBack)
                default:
                    self.sendToWeb(["type": "onGalleryScanComplete",
                                    "payload": ["assetIds": [], "denied": true]])
                }
            }
        }
    }

    /// How far back the search may look. The SDK clamps this before it sends it,
    /// but a host is free to call in with anything, and neither a crash nor a scan
    /// that silently matches nothing is an acceptable answer to a bad number.
    static let monthsBackRange = 1...6

    private func scanAssets(monthsBack: Int) {
        let months = min(max(monthsBack, Self.monthsBackRange.lowerBound), Self.monthsBackRange.upperBound)

        guard let from = Calendar.current.date(byAdding: .month, value: -months, to: Date()) else {
            sendToWeb(["type": "onGalleryScanComplete",
                       "payload": ["assetIds": [], "limited": isLimitedAccess]])
            return
        }

        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "creationDate >= %@", from as NSDate)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

        let assets = PHAsset.fetchAssets(with: .image, options: options)
        let total = assets.count

        // Visible-to-us count with no date filter. If this is 0 the problem is
        // access; if it is large while `total` is 0 the problem is the date range.
        let visible = PHAsset.fetchAssets(with: .image, options: nil).count
        mimicLog("library: \(total) photos since \(Self.mimicDate(from)) (monthsBack \(monthsBack) → \(months)); \(visible) visible in all; limited=\(isLimitedAccess)") // MIMIC
        mimicLog("gates: singleFace=\(Self.requireSingleFace) minFace=\(Int(Self.minFacePixels))px fullBody=\(Self.requireFullBody) (≥\(Self.minLowerBodyJoints) lower joints @\(Self.bodyJointConfidence)) selfieRatio=\(Self.selfieFaceRatio) matchThreshold=\(Self.matchThreshold) loadPixels=\(Int(Self.loadPixels))") // MIMIC
        mimicLog("vision revisions in use: featurePrint=\(VNGenerateImageFeaturePrintRequest().revision) faceRects=\(VNDetectFaceRectanglesRequest().revision) bodyPose=\(VNDetectHumanBodyPoseRequest().revision) (0.78 is only comparable across builds at the same featurePrint revision)") // MIMIC
        logSensitivityPolicy()

        guard total > 0 else {
            sendToWeb(["type": "onGalleryScanComplete",
                       "payload": ["assetIds": [], "limited": isLimitedAccess]])
            return
        }

        let startedAt = Date()

        // Captured once. Anything that resets the flow — a reload, a new scan,
        // starting over — moves scanGeneration past this and ends the loop below.
        let generation = scanGeneration

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var matchedIds: [String] = []
            var lastReport = Date.distantPast

            // Per-gate tallies — which stage a disappointing result came from.
            var noImage = 0
            var noFace = 0
            var noMatch = 0
            var groupSkipped = 0
            var tooSmall = 0
            var notFullBody = 0
            var sensitiveSkipped = 0

            for index in 0..<total {
                // Returning here abandons the whole scan: no further matches, no
                // progress, and no completion message. A superseded scan that still
                // reported its result would overwrite the live one.
                guard self?.scanGeneration == generation else {
                    self?.mimicLog("scan superseded at \(index)/\(total): abandoned, no completion sent") // MIMIC
                    return
                }

                autoreleasepool {
                    let asset = assets.object(at: index)
                    let photoNumber = index + 1

                    let tag = "\(photoNumber)/\(total) \(Self.mimicDate(asset.creationDate)) \(asset.pixelWidth)x\(asset.pixelHeight) \(asset.localIdentifier.prefix(8))" // MIMIC
                    guard let image = self?.loadPhoto(asset: asset) else {
                        // Usually an iCloud-only asset with no local copy.
                        self?.mimicLog("\(tag)  noImage        (no local copy — iCloud only?)") // MIMIC
                        noImage += 1
                        return
                    }

                    guard let outcome = self?.matchPerson(in: image, asset: asset) else { return }

                    switch outcome {
                    case .noFace:
                        self?.mimicLog("\(tag)  noFace") // MIMIC
                        noFace += 1

                    case .group(let faceCount):
                        self?.mimicLog("\(tag)  group          faces=\(faceCount)") // MIMIC
                        groupSkipped += 1

                    case .faceTooSmall(let pixels):
                        self?.mimicLog("\(tag)  faceTooSmall   face=\(pixels)px (min \(Int(Self.minFacePixels)))") // MIMIC
                        tooSmall += 1

                    case .notFullBody(let joints):
                        self?.mimicLog("\(tag)  notFullBody    joints=\(joints) (min \(Self.minLowerBodyJoints))") // MIMIC
                        notFullBody += 1

                    case .scored(let distances, let facePixels, let joints):
                        // A list, not a value, so turning off the single-face gate
                        // does not silently change what is logged.
                        let scores = distances.sorted()
                            .map { String(format: "%.3f", $0) }
                            .joined(separator: " ")
                        guard let distance = distances.min() else { return }

                        let detail = "d=\(String(format: "%.3f", distance)) (threshold \(Self.matchThreshold)) all=[\(scores)] face=\(facePixels)px ref=\(self?.lastReferenceWidth ?? 0)px joints=\(joints)" // MIMIC
                        if distance >= Self.matchThreshold {
                            self?.mimicLog("\(tag)  noMatch        \(detail)") // MIMIC
                            noMatch += 1
                        } else if self?.isSensitiveContent(image) == true {
                            self?.mimicLog("\(tag)  sensitive      \(detail)") // MIMIC
                            sensitiveSkipped += 1
                        } else {
                            self?.mimicLog("\(tag)  ✓ MATCH        \(detail)") // MIMIC
                            matchedIds.append(asset.localIdentifier)

                            // Streamed as found so the grid fills during the scan.
                            // Only the id travels; the page fetches its own pixels.
                            let matchedId = asset.localIdentifier
                            DispatchQueue.main.async {
                                self?.sendToWeb(["type": "onGalleryMatchFound",
                                                 "payload": ["assetId": matchedId,
                                                             "done": photoNumber,
                                                             "total": total]])
                            }
                        }
                    }

                    // Throttled by time, not photo count: per-photo cost varies too
                    // much for "every Nth" to give a predictable update rate.
                    if Date().timeIntervalSince(lastReport) > 0.25 || photoNumber == total {
                        lastReport = Date()
                        DispatchQueue.main.async {
                            self?.sendToWeb(["type": "onGalleryScanProgress",
                                             "payload": ["done": photoNumber, "total": total]])
                        }
                    }
                }
            }

            let elapsed = Date().timeIntervalSince(startedAt)
            let rate = Double(total) / max(elapsed, 0.001)
            self?.mimicLog(String(format: "SUMMARY %d photos in %.1fs (%.1f/s): matched %d · noMatch %d · noFace %d · group %d · tooSmall %d · notFullBody %d · sensitive %d · noImage %d", total, elapsed, rate, matchedIds.count, noMatch, noFace, groupSkipped, tooSmall, notFullBody, sensitiveSkipped, noImage)) // MIMIC

            DispatchQueue.main.async {
                guard self?.scanGeneration == generation else { return }

                self?.sendToWeb(["type": "onGalleryScanComplete",
                                 "payload": ["assetIds": matchedIds,
                                             "limited": self?.isLimitedAccess ?? false]])
            }
        }
    }
}

/// Carries one answer out of the Task above.
///
/// A captured `var` cannot be mutated from a `@Sendable` closure, so the result
/// travels by reference instead. Unchecked is honest here rather than a shrug:
/// the semaphore establishes the ordering — the write happens before `signal`,
/// the read after `wait` — so there is no concurrent access to check.
private final class SensitivityResult: @unchecked Sendable {
    var value = false
}

// MARK: - Sensitive content
//
// Best-effort nudity filtering with Apple's on-device classifier. Everything
// here is written around one fact: the check usually cannot run.

extension PhotoVirtualTryOnViewController {

    /// Prints whether the filter will actually do anything this scan.
    ///
    /// Not optional logging. A scan with no "sensitive" lines has two completely
    /// different explanations — a clean library, or a filter that never ran — and
    /// nothing else in the console tells them apart. Read this alongside the
    /// `sensitive` tally in the summary.
    func logSensitivityPolicy() {
        let policy = SCSensitivityAnalyzer().analysisPolicy
        mimicLog("sensitivity policy (actual): \(policy == .disabled ? "disabled — filter will NOT run" : policy == .simpleInterventions ? "simpleInterventions — filter runs" : policy == .descriptiveInterventions ? "descriptiveInterventions — filter runs" : "unknown \(policy.rawValue)"). The line below is the client's own log, printed whatever the policy.") // MIMIC
        Log.log(category: .pdp, message: "sensitivity filter: OFF — no entitlement, or Sensitive Content Warning is off in Settings")
    }

    /// Whether Apple's classifier says this photo is sensitive.
    ///
    /// Opt-in per device (Settings > Privacy > Sensitive Content Warning) and off
    /// by default, so this usually returns false and costs nothing. Runs last,
    /// only on photos that already matched.
    func isSensitiveContent(_ image: UIImage) -> Bool {
        guard let cgImage = image.cgImage else { return false }
        guard #available(iOS 17.0, *) else { return false }

        let analyzer = SCSensitivityAnalyzer()

        // Apple's contract: check the policy and respect it. Analysing anyway is
        // not a supported path — this is a consent mechanism, not a feature flag.
        guard analyzer.analysisPolicy != .disabled else { return false }

        let semaphore = DispatchSemaphore(value: 0)
        let result = SensitivityResult()

        Task {
            defer { semaphore.signal() }
            do {
                result.value = try await analyzer.analyzeImage(cgImage).isSensitive
            } catch {
                // Shown rather than skipped. An analysis that failed says nothing
                // about the photo, and treating "we could not tell" as "it is
                // sensitive" would hide the user's own photos from them.
                print("\u{26a0}\u{fe0f} Sensitive content analysis failed: \(error)")
            }
        }

        semaphore.wait()
        return result.value
    }
}

// MARK: - Captured photos

/// Photos the user took inside the flow, held for the life of the flow.
///
/// **Nothing here is written to the photo library.** The web layer takes a shot,
/// hands the bytes over once, and then refers to it only by id — so the id has to
/// resolve to bytes somewhere, and this is that somewhere.
///
/// It exists for memory. A 1600px capture is ~1.3MB as a JavaScript string and
/// ~10MB once decoded for display; a dozen of those in a grid is enough for iOS to
/// kill the WebContent process, which is the blank-screen crash
/// `webViewWebContentProcessDidTerminate` exists to recover from. Held here as
/// `Data` in the app process it is ~5MB total, and the web layer holds nothing but
/// a URL per photo.
///
/// File scope, beside `Thumbnail`, because both the view controller and
/// `PhotoSchemeHandler` — which holds no reference to it — have to reach it.
enum CaptureStore {

    /// How many photos the flow will hold. Generous for five slots with retakes,
    /// low enough that the store stays a rounding error against the app's budget.
    static let limit = 12
    private static var held: [String: Data] = [:]
    private static var order: [String] = []

    /// Reads arrive on two background queues and writes on main, so this is not a
    /// place to follow the rest of the file's unsynchronised habit: a torn `Int`
    /// like `scanGeneration` is harmless, a Dictionary mutated during a concurrent
    /// read corrupts the heap. Held only across the dictionary access — `Data` is
    /// a value type, so decoding happens outside.
    private static let lock = NSLock()

    /// False when the store is full. Refusing beats evicting: an evicted photo is
    /// still on screen looking selectable, and the user finds out when the tile
    /// breaks.
    static func store(_ data: Data, id: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard held[id] != nil || held.count < limit else { return false }
        if held[id] == nil { order.append(id) }
        held[id] = data
        return true
    }

    static func data(for id: String) -> Data? {
        lock.lock(); defer { lock.unlock() }
        return held[id]
    }

    static func removeAll() {
        lock.lock(); defer { lock.unlock() }
        held.removeAll()
        order.removeAll()
    }

    static var count: Int {
        lock.lock(); defer { lock.unlock() }
        return held.count
    }

    /// The held bytes at a requested size.
    ///
    /// Returns them untouched when nothing needs shrinking — a capture already
    /// arrives at upload size, so the upload path costs no decode and loses no
    /// quality to a second JPEG pass. Only the grid tile actually resizes.
    static func render(_ data: Data, maxPixel: CGFloat, quality: CGFloat) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        guard longest > maxPixel else { return data }

        let scale = maxPixel / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}

// MARK: - Thumbnails

/// Shared by both delivery paths so a photo looks identical however it arrives.
enum Thumbnail {

    /// Grid tiles. Small and fast — dozens are requested at once.
    static let gridPixels: CGFloat = 256
    static let gridQuality: CGFloat = 0.7

    /// The size a photo is fetched at when React is going to upload it. Big enough
    /// for face and body analysis, small enough that a Blob per photo is not a
    /// memory problem in the web content process.
    static let fullPixels: CGFloat = 1600
    static let fullQuality: CGFloat = 0.85

    /// JPEG bytes for an id, or nil if it cannot be read.
    ///
    /// The id is a `PHAsset.localIdentifier`, or one of the ids `CaptureStore`
    /// holds for a photo taken inside the flow. Both resolve here rather than at
    /// the three call sites, so the scheme handler, the base64 fallback and the
    /// upload fetch all gain captures at once — miss one and photos would work on
    /// most devices and be invisible on exactly the ones already falling back.
    ///
    /// Routing is by key, not by id shape: a localIdentifier is never in the
    /// store, so there is no prefix to parse and no new way to be wrong.
    ///
    /// `allowNetwork` is the iCloud split: grid tiles pass true (~20KB, display
    /// only), upload-size renders never do. Asking PhotoKit for the size we want
    /// means the 12MP original is never decoded, and `jpegData` returns sRGB with
    /// rotation applied and metadata — including GPS — dropped.
    static func jpeg(for localIdentifier: String,
                     maxPixel: CGFloat,
                     quality: CGFloat,
                     allowNetwork: Bool = false) -> Data? {
        if let held = CaptureStore.data(for: localIdentifier) {
            let rendered = CaptureStore.render(held, maxPixel: maxPixel, quality: quality)
            return rendered
        }

        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier],
                                              options: nil).firstObject else { return nil }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = allowNetwork
        options.isSynchronous = true

        var data: Data?
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: maxPixel, height: maxPixel),
            contentMode: .aspectFit,
            options: options
        ) { image, _ in
            data = image?.jpegData(compressionQuality: quality)
        }
        return data
    }
}

extension PhotoVirtualTryOnViewController {

    /// Sends one upload-sized photo to the web layer as a data URI.
    ///
    /// `fetch("swan-photo://…")` is refused by WebKit before the scheme handler
    /// runs, so the bytes have to cross the bridge. One photo per message keeps
    /// the peak bounded however many were chosen.
    func sendFullImage(id: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let startedAt = Date()
            let data = Thumbnail.jpeg(for: id,
                                      maxPixel: Thumbnail.fullPixels,
                                      quality: Thumbnail.fullQuality)
            let ms = Int(Date().timeIntervalSince(startedAt) * 1000)
            self?.mimicLog("full image \(id.prefix(8)): \(data.map { "\($0.count / 1024) KB" } ?? "UNAVAILABLE (iCloud only?)") in \(ms) ms") // MIMIC

            guard let data = data else {
                DispatchQueue.main.async {
                    self?.sendToWeb(["type": "onGalleryFullImage",
                                     "payload": ["id": id, "error": "unavailable"]])
                }
                return
            }

            let dataURI = "data:image/jpeg;base64," + data.base64EncodedString()

            DispatchQueue.main.async {
                self?.sendToWeb(["type": "onGalleryFullImage",
                                 "payload": ["id": id, "dataURI": dataURI]])
            }
        }
    }

    /// Reports how the person is positioned in one photo.
    ///
    /// Both fields are required by the web layer: a reply missing `type` or
    /// `isFullBody` has every photo rejected and the build button never enables.
    func analysePhoto(id: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in

            guard let self = self else { return }

            // The only PhotoKit part. Everything past it works on a decoded image,
            // which is what lets a photo taken in the flow share the same analysis.
            guard
                let asset = PHAsset.fetchAssets(
                    withLocalIdentifiers: [id],
                    options: nil
                ).firstObject,
                let image = self.loadPhoto(asset: asset)
            else {
                DispatchQueue.main.async {
                    self.sendToWeb([
                        "type": "onGalleryPhotoAnalysis",
                        "payload": [
                            "assetId": id,
                            "error": "unavailable"
                        ]
                    ])
                }

                return
            }

            self.analyse(image: image, id: id, captured: false)
        }
    }

    /// The analysis itself, for a photo from anywhere.
    ///
    /// Must be called off the main thread — Vision runs two detection passes here.
    /// `captured` rides along so the web layer can tell a photo it just took from
    /// one the user picked, without a second message type.
    func analyse(image: UIImage, id: String, captured: Bool) {
        guard let cgImage = image.cgImage else {
            DispatchQueue.main.async {
                self.sendToWeb([
                    "type": "onGalleryPhotoAnalysis",
                    "payload": ["assetId": id, "captured": captured, "error": "unavailable"]
                ])
            }
            return
        }

        // Not optional metadata: the web layer rejects any photo this reports
        // false for, whatever `type` says, because a Muse is built from how the
        // whole body reads at each angle. Both fields below are required — a
        // reply missing either one has every photo rejected and the build button
        // never enables.
        let orientation = Self.cgOrientation(image.imageOrientation)

        let joints = self.lowerBodyJointCount(
            in: cgImage,
            orientation: orientation
        )

        let isFullBody = joints >= Self.minLowerBodyJoints

        // Front / Side classification
        let type = self.classifyPhotoType(in: image, joints: joints)
        mimicLog("analysis \(id.prefix(8)) captured=\(captured): type=\(type.rawValue) isFullBody=\(isFullBody) lowerBodyJoints=\(joints)") // MIMIC

        let analysis: [String: Any] = [
            "assetId": id,
            "captured": captured,
            "lowerBodyJoints": joints,
            "isFullBody": isFullBody,
            "type": type.rawValue
        ]

        DispatchQueue.main.async {
            self.sendToWeb([
                "type": "onGalleryPhotoAnalysis",
                "payload": analysis
            ])
        }
    }

    /// Takes one photo the user shot in the flow, then analyses it.
    ///
    /// The bytes are held in memory only — see `CaptureStore`. The reply is the
    /// ordinary analysis message, so the web layer needs no new handler: it stores
    /// the verdict, rejects the photo if it is unusable, and otherwise shows it in
    /// the grid served straight back out of the store.
    func storeCapture(id: String, dataURI: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            func fail(_ reason: String) {
                DispatchQueue.main.async {
                    self.sendToWeb([
                        "type": "onGalleryPhotoAnalysis",
                        "payload": ["assetId": id, "captured": true, "error": reason]
                    ])
                }
            }

            guard !id.isEmpty, let image = Self.image(fromDataURI: dataURI) else {
                fail("unreadable")
                return
            }

            // The bytes as sent, not a re-encode: the web side already captured at
            // upload size and quality, so anything else here loses a generation.
            guard let comma = dataURI.firstIndex(of: ","),
                  let data = Data(base64Encoded: String(dataURI[dataURI.index(after: comma)...])) else {
                fail("unreadable")
                return
            }

            guard CaptureStore.store(data, id: id) else {
                fail("store-full")
                return
            }
            self.analyse(image: image, id: id, captured: true)
        }
    }

    func classifyPhotoType(in image: UIImage, joints: Int) -> PhotoType {
        guard let cgImage = image.cgImage else { return .unknown }

        let faceRequest = VNDetectFaceRectanglesRequest()

        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: Self.cgOrientation(image.imageOrientation),
            options: [:]
        )
        try? handler.perform([faceRequest])

        guard let face = faceRequest.results?.first else { return .unknown }

        // Vision boxes are normalised, so the width *is* the fraction of the frame.
        let ratio = face.boundingBox.width

        // Yaw is read once and logged on both branches. A selfie is accepted at any
        // angle — it is a face reference, not a pose — but without the number in
        // the log there is no way to tell a head-on selfie from a sharply turned
        // one, which is the difference between a good reference and a poor one.
        let yaw = face.yaw?.doubleValue
        mimicLog("  classify: faceRatio=\(String(format: "%.3f", ratio)) (selfie ≥ \(Self.selfieFaceRatio)) yaw=\(yaw.map { String(format: "%.3f", $0) } ?? "n/a") (side > \(Self.sideYawThreshold)) joints=\(joints)") // MIMIC

        if joints < Self.minLowerBodyJoints {
            let turn = yaw.map { String(format: "%.3f", $0) } ?? "n/a"
            return ratio >= Self.selfieFaceRatio ? .selfie : .unknown
        }

        guard let yaw else { return .unknown }
        return abs(yaw) > Self.sideYawThreshold ? .side : .front
    }

    static let thumbnailQueue = DispatchQueue(label: "co.getswan.gallery.thumbnails")

    func sendThumbnail(for id: String) {
        guard !id.isEmpty else { return }

        Self.thumbnailQueue.async { [weak self] in
            // The one place iCloud is allowed: a grid tile is ~20KB and only ever
            // displayed. Analysis and upload stay local-only — we show you a photo
            // you own, we never download one to upload it.
            guard let data = Thumbnail.jpeg(for: id,
                                            maxPixel: Thumbnail.gridPixels,
                                            quality: Thumbnail.gridQuality,
                                            allowNetwork: true) else {
                DispatchQueue.main.async {
                    self?.sendToWeb(["type": "onGalleryThumbnails",
                                     "payload": ["thumbs": [["id": id, "error": "unavailable"]]]])
                }
                return
            }

            DispatchQueue.main.async {
                // Sent in the same `thumbs` array shape as before, so the web side has
                // one code path whether one arrives or many.
                self?.sendToWeb(["type": "onGalleryThumbnails",
                                 "payload": ["thumbs": [["id": id,
                                                         "dataURI": "data:image/jpeg;base64," + data.base64EncodedString()]]]])
            }
        }
    }

    func resetScanState() {
        scanGeneration += 1
        referencePrint = nil
        referencePrintMirrored = nil
        referenceScales = []
        lastReferenceWidth = 0
        isLimitedAccess = false
        debugCropsSaved = 0
        clearDebugImages()
    }

    /// Removes the PNGs from the previous run. They are written to Documents and
    /// nothing else ever deletes them, so without this the folder accumulates
    /// crops from every scan the app has ever done and it stops being obvious
    /// which run produced which file.
    func clearDebugImages() {
        guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return }

        for name in names where name.hasPrefix("swan-debug-") {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(name))
        }
    }
}

// MARK: - Custom scheme handler

final class PhotoSchemeHandler: NSObject, WKURLSchemeHandler {

    private var live = Set<ObjectIdentifier>()
    private let lock = NSLock()

    private func isLive(_ task: WKURLSchemeTask) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return live.contains(ObjectIdentifier(task))
    }

    private func retire(_ task: WKURLSchemeTask) {
        lock.lock(); defer { lock.unlock() }
        live.remove(ObjectIdentifier(task))
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        lock.lock(); live.insert(ObjectIdentifier(task)); lock.unlock()

        guard let url = task.request.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let id = components.queryItems?.first(where: { $0.name == "id" })?.value else {
            finish(task, with: nil)
            return
        }

        // ?size=full is the upload-sized render; anything else is a grid tile.
        let wantsFull = components.queryItems?
            .first(where: { $0.name == "size" })?.value == "full"

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let startedAt = Date()
            // Same split as the base64 fallback: a grid tile may be fetched from
            // iCloud, an upload-sized render may not. This is the primary path, so
            // getting it right here is what stops the fallback being needed at all.
            let data = Thumbnail.jpeg(
                for: id,
                maxPixel: wantsFull ? Thumbnail.fullPixels : Thumbnail.gridPixels,
                quality: wantsFull ? Thumbnail.fullQuality : Thumbnail.gridQuality,
                allowNetwork: !wantsFull
            )
            let ms = Int(Date().timeIntervalSince(startedAt) * 1000)

            DispatchQueue.main.async { self?.finish(task, with: data, url: url) }
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        retire(task)
    }

    private func finish(_ task: WKURLSchemeTask, with data: Data?, url: URL? = nil) {
        guard isLive(task) else { return }
        retire(task)

        guard let data = data, let url = url ?? task.request.url else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        // Access-Control-Allow-Origin because the page is https and this response
        // is a different origin; without it the load is rejected before the bytes
        // are ever looked at.
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "image/jpeg",
                           "Content-Length": "\(data.count)",
                           "Access-Control-Allow-Origin": "*",
                           "Cache-Control": "max-age=300"]
        ) else {
            task.didFailWithError(URLError(.badServerResponse))
            return
        }

        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }
}

// MARK: - Debug image dump

extension PhotoVirtualTryOnViewController {

    func saveDebugImage(_ image: UIImage, name: String) {
        guard debugDumpCrops,
              let data = image.pngData(),
              let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        else { return }
        let url = dir.appendingPathComponent("swan-debug-\(name).png")
        try? data.write(to: url)
    }

    /// EXIF orientation as a readable name. If photos arrive as anything other than
    /// `up`, face boxes are being computed in a rotated space while the crop runs
    /// on unrotated pixels — which silently crops the wrong region.
    static func orientationName(_ orientation: UIImage.Orientation) -> String {
        switch orientation {
        case .up: return "up"
        case .down: return "down"
        case .left: return "left"
        case .right: return "right"
        case .upMirrored: return "upMirror"
        case .downMirrored: return "downMirror"
        case .leftMirrored: return "leftMirror"
        case .rightMirrored: return "rightMirror"
        @unknown default: return "?"
        }
    }
}

// MARK: - Image helpers

extension PhotoVirtualTryOnViewController {

    /// UIGraphicsImageRenderer rather than the older stack-based API: this runs on
    /// the scan's background queue, where per-thread context state is easy to get
    /// wrong.
    func resized(_ image: UIImage, to size: CGSize) -> UIImage? {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// A front-camera selfie is not necessarily oriented the way the user appears
    /// in someone else's photo, and the descriptor is not mirror-invariant — so the
    /// reference is kept both ways and the nearer one wins.
    func mirrored(_ image: UIImage) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let size = CGSize(width: cgImage.width, height: cgImage.height)
        UIGraphicsBeginImageContextWithOptions(size, false, 1)
        defer { UIGraphicsEndImageContext() }
        guard let ctx = UIGraphicsGetCurrentContext() else { return nil }
        ctx.translateBy(x: size.width, y: 0)
        ctx.scaleBy(x: -1, y: 1)
        image.draw(in: CGRect(origin: .zero, size: size))
        return UIGraphicsGetImageFromCurrentImageContext()
    }
}

// MARK: - Vision helpers

extension PhotoVirtualTryOnViewController {

    /// Decodes a `data:image/jpeg;base64,...` string.
    static func image(fromDataURI uri: String) -> UIImage? {
        guard let comma = uri.firstIndex(of: ","),
              let data = Data(base64Encoded: String(uri[uri.index(after: comma)...]))
        else { return nil }
        return UIImage(data: data)
    }

    /// Render size for every photo in the scan. `minFacePixels` is expressed in
    /// these pixels, so the two must be changed together.
    static let loadPixels: CGFloat = 2048

    /// Loads a photo big enough to crop a usable face from, at `loadPixels`.
    ///
    /// `.highQualityFormat` and `.exact` matter: `.fastFormat`/`.fast` hand back
    /// whatever is cached, often a tiny thumbnail, and the descriptor then reads
    /// blur rather than a face. Network stays off — this flow never downloads
    /// from iCloud, so an iCloud-only asset fails here and counts as `noImage`.
    func loadPhoto(asset: PHAsset) -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = false
        options.isSynchronous = true

        var result: UIImage?
        PHImageManager.default().requestImage(
            for: asset,
            // 2048, not 1024: a full-body photo has a small face by construction,
            // and more source pixels buy more accuracy than any threshold change.
            targetSize: CGSize(width: Self.loadPixels, height: Self.loadPixels),
            contentMode: .aspectFit,
            options: options
        ) { image, _ in
            result = image
        }
        return result
    }

    /// Largest face in the image, cropped with padding.
    func croppedFace(from image: UIImage, padding: CGFloat = 0.25) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }

        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: Self.cgOrientation(image.imageOrientation),
            options: [:]
        )
        try? handler.perform([request])

        guard let face = request.results?.max(by: {
            $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height
        }), let cropped = crop(cgImage, to: face.boundingBox, padding: padding) else { return nil }

        return UIImage(cgImage: cropped)
    }

    /// Why a photo did or did not produce a score.
    ///
    /// An enum rather than a tuple of optionals because these outcomes are mutually
    /// exclusive and each needs its own tally — collapsing them into "no result"
    /// is what makes a disappointing scan impossible to explain.
    enum PhotoOutcome {
        case noFace
        case group(faceCount: Int)
        case faceTooSmall(pixels: Int)
        case notFullBody(joints: Int)
        case scored(distances: [Float], facePixels: Int, joints: Int)
    }

    /// Applies the eligibility gates, then compares the surviving face against the
    /// reference.
    ///
    /// The gates run *before* any feature print is computed, so a rejected photo
    /// costs one face-detection pass and nothing more.
    func matchPerson(in image: UIImage, asset: PHAsset) -> PhotoOutcome {
        guard referencePrint != nil, let cgImage = image.cgImage else { return .noFace }

        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: Self.cgOrientation(image.imageOrientation),
            options: [:]
        )
        try? handler.perform([request])

        guard let faces = request.results, !faces.isEmpty else { return .noFace }

        if Self.requireSingleFace && faces.count > 1 {
            return .group(faceCount: faces.count)
        }

        // Vision boxes are normalised, so this is the face's width in real pixels of
        // the render we loaded.
        let widest = faces.map { $0.boundingBox.width * CGFloat(cgImage.width) }.max() ?? 0
        if widest < Self.minFacePixels {
            return .faceTooSmall(pixels: Int(widest))
        }

        // Ordered after the face gates deliberately — pose detection is the most
        // expensive request here, and this way it only runs on photos that already
        // have one usable face.
        let joints = lowerBodyJointCount(in: cgImage,
                                         orientation: Self.cgOrientation(image.imageOrientation))

        // A selfie has no lower body to find, so the full-body gate would reject
        // every one and none would reach the picker. Recognised by the same shape
        // the classifier uses — a face filling enough of the frame — from numbers
        // already in hand, so this costs nothing.
        let isSelfie = widest / CGFloat(cgImage.width) >= Self.selfieFaceRatio
        if Self.requireFullBody && !isSelfie && joints < Self.minLowerBodyJoints {
            return .notFullBody(joints: joints)
        }

        // Compare like with like: a soft 120px face is measured against a reference
        // degraded to 120px, not against the sharp original.
        guard let reference = nearestReference(for: widest) else { return .noFace }

        var distances: [Float] = []
        for face in faces {
            guard let cropped = crop(cgImage, to: face.boundingBox),
                  let candidate = facePrint(fromFace: cropped) else { continue }

            // Nearer of the reference and its mirror — see referencePrintMirrored.
            var distance: Float = 0
            guard (try? reference.print.computeDistance(&distance, to: candidate)) != nil else { continue }
            if let mirrored = reference.mirrored {
                var mirroredDistance: Float = 0
                if (try? mirrored.computeDistance(&mirroredDistance, to: candidate)) != nil {
                    distance = min(distance, mirroredDistance)
                }
            }
            distances.append(distance)

            // Distance is in the filename, so the closest crops can be found and
            // eyeballed without cross-referencing the console.
            if debugCropsSaved < Self.debugCropLimit {
                debugCropsSaved += 1
                saveDebugImage(UIImage(cgImage: cropped),
                               name: String(format: "%02d-d%.3f", debugCropsSaved, distance))
            }
        }

        guard !distances.isEmpty else { return .noFace }
        lastReferenceWidth = Int(reference.sourceWidth)
        return .scored(distances: distances, facePixels: Int(widest), joints: joints)
    }

    /// How many of the four lower-body joints Vision can find, above the confidence
    /// floor. Knees and ankles only: shoulders and hips are present in a headshot
    /// too, so they say nothing about whether the whole person is in frame.
    func lowerBodyJointCount(in cgImage: CGImage,
                             orientation: CGImagePropertyOrientation) -> Int {
        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        try? handler.perform([request])

        guard let observation = request.results?.first else { return 0 }

        let lowerBody: [VNHumanBodyPoseObservation.JointName] =
            [.leftAnkle, .rightAnkle, .leftKnee, .rightKnee]

        return lowerBody.reduce(into: 0) { count, joint in
            let confidence = (try? observation.recognizedPoint(joint))?.confidence ?? 0
            if confidence >= Self.bodyJointConfidence { count += 1 }
        }
    }

    /// Face widths the reference is pre-degraded to, in pixels of the loaded render.
    /// Chosen to bracket what the gates actually let through: the floor is
    /// `minFacePixels`, the top is a close-up portrait.
    static let referenceScaleWidths: [CGFloat] = [120, 160, 210, 280, 380]

    /// Renders the reference face down to each ladder width and back up, so it
    /// carries the same loss a candidate of that size does.
    func buildReferenceScales(from faceCrop: UIImage) {
        let flipped = mirrored(faceCrop)

        referenceScales = Self.referenceScaleWidths.compactMap { width -> ScaledReference? in
            let size = CGSize(width: width, height: width)

            guard let degraded = resized(faceCrop, to: size),
                  let cgImage = degraded.cgImage,
                  let print0 = facePrint(fromFace: cgImage) else { return nil }

            let mirroredPrint = flipped
                .flatMap { resized($0, to: size) }
                .flatMap { $0.cgImage }
                .flatMap { facePrint(fromFace: $0) }

            return ScaledReference(sourceWidth: width, print: print0, mirrored: mirroredPrint)
        }
    }

    /// The reference whose resolution is closest to this candidate's.
    func nearestReference(for faceWidth: CGFloat) -> ScaledReference? {
        referenceScales.min {
            abs($0.sourceWidth - faceWidth) < abs($1.sourceWidth - faceWidth)
        }
    }

    /// Every face crop is squared off to this before printing.
    ///
    /// Unnormalised, the same face at half size scored 0.595 against ~1.05 for a
    /// different person — most of the range was going on size rather than identity.
    static let faceNormalSize = CGSize(width: 224, height: 224)

    /// The only way a face should ever be printed. Both the reference and every
    /// candidate go through here, so they cannot drift apart.
    func facePrint(fromFace cgImage: CGImage) -> VNFeaturePrintObservation? {
        guard let normalised = resized(UIImage(cgImage: cgImage), to: Self.faceNormalSize)
        else { return nil }
        return featurePrint(from: normalised)
    }

    /// NOTE: this is a general *image similarity* descriptor, not a face-identity
    /// embedding — it partly encodes lighting, hair and background. Prefer
    /// `facePrint(fromFace:)` for faces; this is the raw call underneath it.
    func featurePrint(from image: UIImage) -> VNFeaturePrintObservation? {
        guard let cgImage = image.cgImage else { return nil }
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try? handler.perform([request])
        return request.results?.first
    }

    /// Vision boxes are normalised with a bottom-left origin; CGImage is top-left.
    /// `padding` is a fraction of the face box. More padding keeps hair and chin;
    /// it also drags in background, which this descriptor happily encodes — the
    /// self-test measures exactly what that trade costs.
    func crop(_ image: CGImage, to boundingBox: CGRect, padding: CGFloat = 0.25) -> CGImage? {
        let imageWidth = CGFloat(image.width)
        let imageHeight = CGFloat(image.height)

        let rect = CGRect(x: boundingBox.origin.x * imageWidth,
                          y: (1 - boundingBox.origin.y - boundingBox.height) * imageHeight,
                          width: boundingBox.width * imageWidth,
                          height: boundingBox.height * imageHeight)

        let padded = rect.insetBy(dx: -rect.width * padding, dy: -rect.height * padding)
        let clamped = padded.intersection(CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight))
        guard clamped.width > 1, clamped.height > 1 else { return nil }

        return image.cropping(to: clamped)
    }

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

// swiftlint:enable multiline_literal_brackets

// MARK: - Weak bridge proxy

/// Breaks the retain cycle described in `setupWebView`.
final class BridgeProxy: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}

// MARK: - MIMIC instrumentation helpers                                                 // MIMIC

extension PhotoVirtualTryOnViewController {                                             // MIMIC
    static let mimicStart = Date()                                                      // MIMIC

    /// Console line with seconds since launch; filter the Xcode console on "[mimic]".   // MIMIC
    func mimicLog(_ message: String) {                                                  // MIMIC
        print(String(format: "[mimic %7.2f] ", Date().timeIntervalSince(Self.mimicStart)) + message) // MIMIC
    }                                                                                   // MIMIC

    /// Outgoing messages, minus the per-photo floods (thumbnails, full images, progress). // MIMIC
    func mimicLogOutgoing(_ message: [String: Any]) {                                   // MIMIC
        let type = message["type"] as? String ?? "?"                                    // MIMIC
        guard !["onGalleryThumbnails", "onGalleryFullImage", "onGalleryScanProgress", "onGalleryMatchFound"].contains(type) else { return } // MIMIC
        var payload = (message["payload"] as? [String: Any]) ?? [:]                     // MIMIC
        if let ids = payload["assetIds"] as? [String] { payload["assetIds"] = "<\(ids.count) ids>" } // MIMIC
        if type == "RENDER_COMPONENT", var props = message["props"] as? [String: Any] { // MIMIC
            props["token"] = "<redacted>"; props["config"] = props["config"] == nil ? nil : "<theme>" // MIMIC
            payload = ["component": message["componentName"] ?? "?", "props": props]   // MIMIC
        }                                                                               // MIMIC
        mimicLog("→ \(type) \(payload)")                                               // MIMIC
    }                                                                                   // MIMIC

    static func mimicDate(_ date: Date?) -> String {                                    // MIMIC
        guard let date = date else { return "no-date" }                                 // MIMIC
        return mimicDateFormatter.string(from: date)                                    // MIMIC
    }                                                                                   // MIMIC

    /// One formatter for the whole scan: building one per photo would slow the scan    // MIMIC
    /// and make the SUMMARY's photos-per-second worse than the client's.               // MIMIC
    static let mimicDateFormatter: DateFormatter = {                                    // MIMIC
        let formatter = DateFormatter()                                                 // MIMIC
        formatter.dateFormat = "yyyy-MM-dd"                                             // MIMIC
        return formatter                                                                // MIMIC
    }()                                                                                 // MIMIC

    static func mimicAccessName(_ status: PHAuthorizationStatus) -> String {            // MIMIC
        switch status {                                                                 // MIMIC
        case .authorized: return "full"                                                 // MIMIC
        case .limited: return "limited"                                                 // MIMIC
        case .denied: return "denied"                                                   // MIMIC
        case .restricted: return "restricted"                                           // MIMIC
        case .notDetermined: return "notDetermined"                                     // MIMIC
        @unknown default: return "unknown"                                              // MIMIC
        }                                                                               // MIMIC
    }                                                                                   // MIMIC
}                                                                                       // MIMIC
