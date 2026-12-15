// Swan Gallery Pick host: camera permission, page load failures, and the weak bridge proxy.

import UIKit
import WebKit
import Photos
import PhotosUI
import SwanGalleryPick

// MARK: - Camera

extension ViewController: WKUIDelegate {

    /// Required on iOS 15+: without it the camera never opens.
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        // Only the camera, and only for the page we loaded. A blanket grant would give
        // any site the web view reaches a live camera.
        guard type == .camera, origin.host == sdkURL.host else {
            decisionHandler(.deny)
            return
        }
        decisionHandler(.grant)
    }
}

// MARK: - Load failures

extension ViewController: WKNavigationDelegate {

    /// The web page's process was killed, usually for memory. Reloaded, but only up to
    /// `maxProcessReloads` times so a page that always runs out of memory stops.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        setKeepAwake(false)
        guard processReloads < Self.maxProcessReloads else {
            print("\u{1f480} Web content process terminated again — giving up after \(processReloads) reloads")
            pageDidFail("The gallery didn't open. Try again.")
            return
        }

        processReloads += 1
        print("\u{1f480} Web content process terminated — reloading (\(processReloads)/\(Self.maxProcessReloads))")
        startWebReadyWatchdog()
        webView.reload()
    }

    // Without these, a page that cannot be reached is a blank screen with nothing logged.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if Self.cancelled(error) { return }
        webReadyWatchdog?.cancel()
        print("❌ Could not reach \(sdkURL): \(error.localizedDescription)")
        pageDidFail("Could not reach the gallery. Check your connection and try again.")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if Self.cancelled(error) { return }
        webReadyWatchdog?.cancel()
        print("❌ Navigation failed: \(error.localizedDescription)")
        pageDidFail("Could not open the gallery. Try again.")
    }

    /// An HTTP error on the page means the flow never starts. (An unpublished version
    /// folder is redirected to the latest release instead.)
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.isForMainFrame,
           let response = navigationResponse.response as? HTTPURLResponse,
           response.statusCode >= 400 {
            print("❌ \(response.statusCode) for \(response.url?.absoluteString ?? "?") — check sdkURL")
            pageDidFail("The gallery didn't open (\(response.statusCode)). Try again.")
        }
        decisionHandler(.allow)
    }

    /// Logs when the version in `sdkURL` was not published and the latest release
    /// loaded instead.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard sdkURL.path.hasPrefix("/v"), let landed = webView.url, landed.path != sdkURL.path else { return }
        print("⚠️ Asked for \(sdkURL.path), got \(landed.path) — that version is not published; the latest release loaded instead")
    }
}

// MARK: - Weak bridge proxy

/// Holds the view controller weakly, so the content controller does not keep it alive.
final class BridgeProxy: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
