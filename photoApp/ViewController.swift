// Swan Gallery Pick host: loads the Swan page, passes it the session and answers its messages.
// The scan itself runs in the SwanGalleryPick package; this file is the integration example.

import UIKit
import WebKit
import Photos
import PhotosUI
import SwanGalleryPick

final class ViewController: UIViewController {

    // MARK: - Settings
    // The values to fill in (shop, shopper, months, theme) are in `SwanHostSettings.swift`;
    // the page URL for each build in `SwanEnvironment.swift`, email and token in `SwanSession.swift`.

    /// The Swan page for this build (sandbox or production, see `SwanEnvironment`).
    let sdkURL = SwanEnvironment.current.pageURL

    /// Name of the message handler the page posts to.
    static let bridgeName = "swanBridge"


    // MARK: - Photo scheme

    /// Custom URL scheme that serves photos straight into <img src>. Must not be a
    /// scheme WebKit already handles: registering "http" or "https" throws.
    static let photoScheme = "swan-photo"

    // MARK: - Scan engine

    /// The scan engine from the package. Created with the signed-in email, so results kept
    /// on the phone between scans are filed under the account, as the app did before.
    var scanner: SwanGalleryPick?

    var webView: WKWebView!

    /// Who is signed in. Set before the page loads, so `WEB_READY` always has a token.
    var session: SwanSession?
    var webReadyWatchdog: DispatchWorkItem?

    // MARK: - Reloads

    /// Reloads after the web page's process crashed, and the most allowed.
    var processReloads = 0
    static let maxProcessReloads = 3

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        // The screen is let sleep again whenever the app leaves the foreground.
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground),
                                               name: UIApplication.didEnterBackgroundNotification, object: nil)
        // The web view is created after sign-in. Building it here would block the
        // main thread and freeze the email field while the page loads.
    }

    /// Set once the view is on screen; the sign-in screen cannot be presented from
    /// `viewDidLoad` because the view is not in a window yet.
    private var started = false

    /// The sign-in screen, while the gallery page loads. Nil once the page is shown.
    private weak var signInController: SwanSessionViewController?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else { return }
        started = true
        presentSignIn(existing: SwanSession.restoreIfAlive())
    }

    /// The page has sent WEB_READY and is waiting for RENDER_COMPONENT.
    var webReady = false

    /// Signed in. The sign-in screen shows a spinner until the page is ready, so a
    /// slow load is not a white screen.
    func openGallery(with session: SwanSession) {
        self.session = session
        scanner?.accountEmail = session.email
        signInController?.beginOpeningGallery()
        // Wait one run-loop turn so the spinner shows before WebKit blocks the main thread.
        DispatchQueue.main.async { [weak self] in
            self?.loadGalleryPage()
        }
    }

    /// Creates the scanner and the web view on first use and loads the page. Renders at
    /// once when the page has already sent WEB_READY.
    private func loadGalleryPage() {
        if scanner == nil { setupScanner() }
        if webView == nil { setupWebView() }
        if webReady {
            revealGallery()
            return
        }
        startWebReadyWatchdog()
        webView.load(URLRequest(url: sdkURL))
    }

    /// Renders the gallery and closes the sign-in screen.
    func revealGallery() {
        renderGallery()
        guard let signIn = signInController else { return }
        signInController = nil
        signIn.dismiss(animated: true)
    }

    /// The page will not load: shows the error on the sign-in screen.
    func pageDidFail(_ message: String) {
        guard signInController != nil else { return }
        webReadyWatchdog?.cancel()
        webReady = false
        signInController?.showPageError(message)
    }

    /// Sends RENDER_COMPONENT for GalleryPick with the signed-in session. Never sent
    /// without one: the page cannot upload without a token.
    func renderGallery() {
        guard let session = session else { return }
        // Loads the models in the background while the user is on the intro and selfie
        // screens, so the scan does not wait for them.
        scanner?.warmUp()
        sendToWeb([
            "type": "RENDER_COMPONENT",
            "componentName": "GalleryPick",
            "props": [
                "userDetails": [
                    "email": session.email,
                    "shopDomain": SwanHostSettings.shopDomain,
                    "gender": SwanHostSettings.userGender,
                    // Left out when nil, so the page sees no height rather than null.
                    "heightInCm": SwanHostSettings.userHeightCm as Any,
                ].compactMapValues { $0 },
                "token": session.token,
                "config": SwanHostSettings.theme,
                "monthsBack": SwanHostSettings.monthsBack,
            ]
        ])
    }

    // MARK: - Session renewal (the sample's own; a shipped app does this with its token server)

    /// Mints a new session for the signed-in email when the current token has under
    /// `SwanSessionConfig.renewMargin` left, so a build wait cannot outlive it. Keeps the old one on failure.
    func renewSessionIfNeeded() async {
        guard let until = session?.validUntil, until.timeIntervalSinceNow < SwanSessionConfig.renewMargin else { return }
        await renewSession(force: false)
    }

    func renewSession(force: Bool) async {
        guard let current = session else { return }
        do {
            let fresh = try await SwanSessionClient.createSession(email: current.email, name: current.name)
            fresh.save()
            session = fresh
        } catch {
            print("\u{274c} session renew failed\(force ? "" : " (token near expiry)") — \(error.localizedDescription)")
        }
    }

    /// Shows the sign-in screen. It stays up until the page is ready, and with a live
    /// session it offers that email and a Continue button.
    func presentSignIn(existing: SwanSession? = nil) {
        let signIn = SwanSessionViewController(existing: existing)
        signIn.modalPresentationStyle = .fullScreen
        signIn.onSignedIn = { [weak self] session in
            self?.openGallery(with: session)
        }
        signIn.onRetryPage = { [weak self] in
            DispatchQueue.main.async { self?.loadGalleryPage() }
        }
        signInController = signIn
        present(signIn, animated: false)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        webView?.configuration.userContentController
            .removeScriptMessageHandler(forName: Self.bridgeName)
        webReadyWatchdog?.cancel()
        setKeepAwake(false)
    }

    /// Keeps the screen on while photos upload and the Muse builds, so a locked phone does not
    /// suspend the page mid-way; cleared on every end state and whenever the app leaves the foreground.
    func setKeepAwake(_ on: Bool) {
        UIApplication.shared.isIdleTimerDisabled = on
    }

    @objc private func appDidEnterBackground() { setKeepAwake(false) }

    // MARK: - Setup

    func setupWebView() {
        guard webView == nil else { return }
        let contentController = WKUserContentController()

        // The content controller holds its handler strongly, so passing `self` would
        // leak this view controller. The proxy holds it weakly.
        contentController.add(BridgeProxy(target: self), name: Self.bridgeName)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        // Without these the camera opens fullscreen and the voice guidance is muted.
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        // Lets the page use <img src="swan-photo://…"> instead of sending photo bytes
        // over the bridge. Base64 over the bridge is the fallback.
        if let handler = scanner?.photoSchemeHandler {
            configuration.setURLSchemeHandler(handler, forURLScheme: Self.photoScheme)
        }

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

    /// A load cancelled by a newer one. Not a failure.
    static func cancelled(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
    }

    /// How long to wait for WEB_READY before offering Try again. Generous, since a
    /// first load on a slow connection also downloads a model.
    static let webReadyTimeout: TimeInterval = 30

    /// Shows an error if WEB_READY never arrives. A script error in the page loads
    /// fine but leaves a blank page, so only this catches it.
    func startWebReadyWatchdog() {
        webReadyWatchdog?.cancel()
        let work = DispatchWorkItem { [weak self] in
            print("⏰ No WEB_READY within \(Int(Self.webReadyTimeout))s — the bundle probably threw. Check Web Inspector.")
            self?.pageDidFail("The gallery didn't open. Check your connection and try again.")
        }
        webReadyWatchdog = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.webReadyTimeout, execute: work)
    }

    // MARK: - Sending to web

    /// Posts a message to the page. Passed as an argument, not built into a string,
    /// because U+2028/U+2029 are valid in JSON but break JavaScript source.
    func sendToWeb(_ payload: [String: Any]) {
        webView.callAsyncJavaScript(
            "window.postMessage(payload, window.location.origin);",
            arguments: ["payload": payload],
            in: nil,
            in: .page
        ) { result in
            if case .failure(let error) = result {
                print("❌ sendToWeb failed: \(error)")
            }
        }
    }
}
