// Swan Gallery Pick host: the scanner from the package, and how its messages reach the page.

import UIKit
import WebKit
import Photos
import PhotosUI
import SwanGalleryPick

extension ViewController {

    // MARK: - Scanner

    /// Creates the package's scanner once. Everything it sends to the page comes back
    /// through `didEmitWebMessage` below and is posted into the web view.
    func setupScanner() {
        guard scanner == nil else { return }
        let scanner = SwanGalleryPick(
            configuration: SwanConfiguration(
                accountEmail: session?.email ?? "",
                monthsBack: SwanHostSettings.monthsBack
                // Scan reports are on by default; `logs: false` here turns them off.
            ),
            pageURL: sdkURL
        )
        scanner.delegate = self
        self.scanner = scanner
    }

}

// MARK: - Scan messages

extension ViewController: SwanDelegate {

    /// The scan's messages, in the page's own format: `onGalleryScanProgress`,
    /// `onGalleryMatchFound`, `onGalleryScanComplete` and the rest. Forwarded as they are.
    /// The structured callbacks (`didUpdate`, `didComplete`, `didFail`) carry the same
    /// events; a host that posts this one leaves those alone, or the page hears everything twice.
    func swan(_ scanner: SwanGalleryPick, didEmitWebMessage message: [String: Any]) {
        sendToWeb(message)
    }
}
