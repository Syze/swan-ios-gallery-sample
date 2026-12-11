// The values the client's app passes into PhotoVirtualTryOnViewController.Configuration.
// Mirrors photoApp/ViewController.swift's settings; only the SDK URL is the point of the test.

import Foundation

enum MimicConfig {

    /// The page under test. The only thing the client can change after their code freeze.
    /// 1.3.47 on the dev CDN: the first page that shows matches sent without `type`.
    static let sdkURL = URL(string: "https://dhua7f26rck7x.cloudfront.net/v1.3.47/index.html")!

    /// Same as photoApp's `ViewController.shopDomain`.
    static let shopDomain = "swantestflight"

    /// Same as photoApp's `ViewController.userGender` (""), which the client's API takes as nil:
    /// the page then shows its gender screen.
    static let gender: String? = nil

    /// Same as photoApp's `ViewController.userHeightCm` (nil): the page shows its height screen.
    static let heightInCm: Int? = nil

    /// Not set, so the client's default applies: 6, clamped to 1...6 by their Configuration.
    /// (photoApp uses 12; the client's controller cannot go past 6.)
    static let monthsBack: Int? = nil

    /// "Instrumented" or "Verbatim", for the host screen.
    static var variant: String {
        #if CLIENT_MIMIC_INSTRUMENTED
        return "Instrumented"
        #else
        return "Verbatim"
        #endif
    }

    /// The version segment of `sdkURL`, e.g. "v1.3.46".
    static var versionLabel: String {
        sdkURL.pathComponents.first { $0.hasPrefix("v") && $0.dropFirst().first?.isNumber == true } ?? ""
    }

    /// Copied from photoApp's `ViewController.theme`, so the page looks the same.
    static let theme: [String: Any] = [
        "appName": "SWAN",
        "content": [
            "galleryPick": [
                "introPage": [
                    "headingTitle": "Create your Muse.",
                    "subHeadingTitle": "Take a selfie and we’ll find photos of you to measure from. Then see anything on you, in your size.",
                    "buttonText": "Start",
                    "footerText": "About a minute. Nothing leaves your phone until you approve it. \(versionLabel)",
                ],
                "selfiePage": [
                    "headingTitle": "First, a quick selfie.",
                    "subHeadingTitle": "We use it to find photos of you on this phone. It stays on your phone.",
                    "buttonText": "Use this photo",
                    "footerText": "Next, your phone will ask for photo access. Choose Allow Full Access so we can search your library. The search runs on your phone.",
                    "permissionText": "",
                ],
                "searchingPage": [
                    "headingTitle": "Finding photos of you.",
                    "subHeadingTitle": "We're looking for a selfie and clear, full-length photos from the front and side.",
                    "progressPreText": "Looking through your photos…",
                    "progressPostText": "",
                ],
                "pickerPage": [
                    "scanningHeadingTitle": "Finding photos of you.",
                    "scanningSubHeadingTitle": "We're looking for a selfie and clear, full-length photos from the front and side.",
                    "scanningStatusText": "Found",
                    "scanningStatusPostText": "",
                    "headingTitle": "Here's what we picked.",
                    "subHeadingTitle": "We'll measure you from these. Swap any you'd rather not use.",
                    "buttonText": "Build my Muse",
                ],
                "heightPage": [
                    "subHeadingTitle": "",
                ],
                "genderPage": [
                    "subHeadingTitle": "",
                ],
                "common": [
                    "keepAppOpenNote": "",
                    "poweredBy": "",
                    "notUploadedNote": "Keep the app open. Nothing has been uploaded."
                ],
            ] as [String: Any],
        ] as [String: Any],
    ]
}
