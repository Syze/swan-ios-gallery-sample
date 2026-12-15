// Swan Gallery Pick host: what the page sends, and the flow's callbacks.

import UIKit
import WebKit
import Photos
import PhotosUI
import SwanGalleryPick

// MARK: - Receiving from web

extension ViewController: WKScriptMessageHandler {

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        // Accept a JSON string or a dictionary; anything else is logged, not dropped silently.
        let body: [String: Any]?
        switch message.body {
        case let string as String:
            body = (try? JSONSerialization.jsonObject(with: Data(string.utf8))) as? [String: Any]
        case let dictionary as [String: Any]:
            body = dictionary
        default:
            print("⚠️ Bridge got unsupported body: \(type(of: message.body))")
            return
        }

        guard let payload = body, let type = payload["type"] as? String else {
            return
        }

        switch type {
        case "WEB_READY":
            webReadyWatchdog?.cancel()
            // A new or reloaded page has no state, so nothing held here, captures
            // included, is still valid.
            scanner?.clearCaptures()
            scanner?.reset()
            webReady = true
            // A reloaded page gets a token with enough life left for a build wait.
            if session != nil { Task { await renewSessionIfNeeded(); revealGallery() } }

        case "GALLERY_SCAN_START":
            let filters = payload["payload"] as? [String: Any] ?? [:]
            scanner?.startScan(monthsBack: filters["monthsBack"] as? Int ?? SwanHostSettings.monthsBack,
                               referenceImage: filters["referenceImage"] as? String,
                               referenceImages: filters["referenceImages"] as? [String])

        case "GALLERY_THUMBNAILS":
            // Fallback: one photo the custom scheme could not load, asked for per tile.
            let thumbId = (payload["payload"] as? [String: Any])?["assetId"] as? String ?? ""
            scanner?.sendThumbnail(for: thumbId)

        case "GALLERY_FULL_IMAGE":
            // One photo per request: fetch() cannot reach the custom scheme, and a
            // whole selection in one message would be megabytes of base64.
            let assetId = (payload["payload"] as? [String: Any])?["assetId"] as? String ?? ""
            scanner?.sendFullImage(id: assetId)

        case "OPEN_SETTINGS":
            // A web page cannot open the Settings app, so the host does it.
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }

        case "GALLERY_PICK_MORE":
            // Reopens iOS's limited-library picker so the user can share more photos. One presentation at a
            // time: with iOS's own limited-access alert or an earlier picker still up, a second present
            // would throw and end the app, so the ask is refused and reported instead.
            if presentedViewController != nil {
                scanner?.notePickMoreBlocked()
                sendToWeb(["type": "onGalleryPickMore", "payload": ["state": "blocked", "reason": "already_presenting"]])
                break
            }
            scanner?.notePickMoreOpened()
            sendToWeb(["type": "onGalleryPickMore", "payload": ["state": "opened"]])
            PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: self) { [weak self] added in
                guard let self = self, !added.isEmpty else { return }
                // The page still holds the selfie, so telling it to scan again is enough.
                self.sendToWeb(["type": "onGalleryPickedMore", "payload": ["added": added.count]])
            }

        case "WEB_LOG":
            // The page's console trace. Not printed: it carries request bodies.
            break

        case "GALLERY_TOKEN_EXPIRED":
            // The page's token was refused mid-build: mint a new session and send it again.
            Task { await renewSession(force: true); renderGallery() }

        case "GALLERY_RESET":
            // A new scan or an abandoned flow: clear everything from the previous run.
            scanner?.reset()
            setKeepAwake(false)

        case "GALLERY_ANALYSE_PHOTO":
            // The user selected a photo.
            let photoId = (payload["payload"] as? [String: Any])?["assetId"] as? String ?? ""
            scanner?.analysePhoto(id: photoId)

        case "GALLERY_CAPTURE_PHOTO":
            // A photo taken inside the flow. Held in memory, analysed like any other,
            // never written to the photo library.
            let capture = payload["payload"] as? [String: Any] ?? [:]
            let captureId = capture["id"] as? String ?? ""
            let captureURI = capture["dataURI"] as? String ?? ""
            scanner?.storeCapture(id: captureId, dataURI: captureURI)

        case "GALLERY_CLEAR_CAPTURES":
            // Separate from GALLERY_RESET: a capture must survive a rescan for more photos.
            scanner?.clearCaptures()

        case "SCHEME_TEST_RESULT":
            // The page reports whether the photo scheme works. Nothing to do.
            break

        case "COMPONENT_CALLBACK":
            let name = payload["callbackName"] as? String ?? ""
            let result = payload["payload"] as? [String: Any] ?? [:]
            scanner?.noteWebCallback(name: name, result: result)
            handleCallback(name, result)

        default:
            print("⚠️ Unhandled message type: \(type)")
        }
    }

    /// Everything the flow reports. Replace each case with your own handling;
    /// some payloads carry signed URLs and the user's email, so keep them out of logs.
    func handleCallback(_ name: String, _ result: [String: Any]) {
        switch name {
        case "onUploadStart":
            // Photos are going up: `photoCount`; `background` is true while the user is still picking.
            setKeepAwake(true)
        case "onUploadEnd":
            // One file is up or failed (`uploaded`, `kind`, `assetId`); a Live Photo's video reports separately.
            break
        case "onCaptureComplete":
            // The camera fallback finished: `photoIds`. Upload follows.
            break
        case "onImageSelect":
            // A photo tapped in the picker: `assetId`, `selected` (false is a deselect), `count`.
            break
        case "onLoadMore":
            // The user asked for more photos: `path` is "shared_library" or "older_photos".
            break
        case "onMuseStart":
            // The Muse build was requested: `photoIds`.
            setKeepAwake(true)
        case "onMuseEnd":
            // The build settled: `status`, `phase`, `museId`, `message`; `data` holds `missingRoles` and `rejectedPhotos`.
            setKeepAwake(false)
        case "onMuseSocketOpen":
            // The build socket connected: `museId`.
            break
        case "onMuseSocketClose":
            // The build socket closed: `code` (1000 normal, 1006 dropped), `reason`, `wasClean`; `early` when before the build settled.
            break
        case "onComplete":
            // The end of the flow: `museId`, `museStatus`, server `photoIds` (what POST /muse/build takes), `heightInCm`, `museImages`.
            setKeepAwake(false)
        case "onError":
            // `stage` is photos, upload or muse, with `message` and `failedCount`; the page already shows the user an error.
            setKeepAwake(false)
        default:
            break
        }
    }
}
