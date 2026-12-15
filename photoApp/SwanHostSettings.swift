// Swan Gallery Pick host settings: the values to fill in before running.
// The page URL and API keys for each build are in `SwanEnvironment.swift`;
// email and token come from `SwanSession.swift`.

import Foundation

enum SwanHostSettings {

    /// Your shop's id, the same for every build, and the shopper's gender: "male" or "female" skips the
    /// flow's gender screen; anything else, or empty, shows it.
    static let shopDomain = "swantestflight"
    static let userGender = ""        // "male" | "female"

    /// Optional height in cm (a number or a string). Between 152 and 213 the height
    /// screen is skipped; otherwise it is shown and `onComplete` returns the answer.
    static let userHeightCm: Any? = nil

    /// How many months back the library search goes (1–36). Older photos are
    /// reached only through "Load more". 12 is the default.
    static let monthsBack = 12

    /// Brand styling and text, passed to the page as `config`: `style` sets CSS
    /// variables, `content` replaces text. Every key is optional and not validated.
    static let theme: [String: Any] = [
        "appName": "SWAN",
        "content": [
            "galleryPick": [
                "introPage": [
                    "headingTitle": "Create your Muse.",
                    "subHeadingTitle": "Take a selfie and we’ll find photos of you to measure from. Then see anything on you, in your size.",
                    "buttonText": "Start",
                    "footerText": "About a minute. Nothing leaves your phone until you approve it.\(SwanEnvironment.current.versionLabel.isEmpty ? "" : " " + SwanEnvironment.current.versionLabel)",
                ],
                "selfiePage": [
                    "headingTitle": "First, a quick selfie.",
                    "subHeadingTitle": "We use it to find photos of you on this phone. It stays on your phone.",
                    "buttonText": "Use this photo",
                    "footerText": "Next, your phone will ask for photo access. Choose Allow Full Access so we can search your library. The search runs on your phone.",
                    // A second note under the button. Empty so it does not repeat the footer.
                    "permissionText": "",
                ],
                "searchingPage": [
                    "headingTitle": "Finding photos of you.",
                    "subHeadingTitle": "We're looking for a selfie and clear, full-length photos from the front and side.",
                    // Text before and after the "13 of 1567" progress count.
                    "progressPreText": "Looking through your photos…",
                    "progressPostText": "",
                ],
                "pickerPage": [
                    "scanningHeadingTitle": "Finding photos of you.",
                    "scanningSubHeadingTitle": "We're looking for a selfie and clear, full-length photos from the front and side.",
                    // Text before and after the photo count while the scan runs.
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
                    // Footer on the searching screen and while the grid is still filling.
                    "keepAppOpenNote": "",
                    "poweredBy": "",
                    "notUploadedNote": "Keep the app open. Nothing has been uploaded."
                ],
            ] as [String: Any],
        ] as [String: Any],
    ]
}
