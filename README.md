# Swan Gallery Pick — iOS SDK demo

An iOS app that hosts the Swan Gallery Pick flow with the `SwanGalleryPick`
Swift package: the web page in a `WKWebView`, the sign-in, and a controller
that hands the page's messages to the package. The package scans the photo
library, matches the shopper's face on the phone, ranks the photos and serves
the selected ones. This branch is the integration example for the package;
the `dev` and `master` branches carry the same app with the scan code inside
the app instead.

## Requirements

- Xcode 27 or later (the MediaPipe Swift package is built with its compiler;
  Xcode 26 cannot read it), iOS 17.6 or later on the device.
- A physical iPhone. The simulator has no camera and no photo library worth
  scanning.
- Swan API keys for the environment the page is built against.

## Run it

1. Clone `https://github.com/Syze/ios-gallerypick-sdk.git` next to this folder,
   so `../ios-gallerypick-sdk` resolves. The project links the package by that local path. Open
   `photoApp.xcodeproj`; Xcode then fetches the MediaPipe Swift package the
   package depends on (pinned to 1.4.0 inside the package) and waits for that
   download on the first build.
2. `photoApp/SwanEnvironment.swift` holds what differs between a sandbox and
   a production build: the Swan page URL, the session URL and the API key. The sandbox values are
   Swan's development environment and its dev page CDN (whose versions are
   numbered separately from production's), so the sample runs as it is; fill
   in the production values for your account. In a shipped app the session token
   comes from your own server and the key never ships; the sample mints it on
   the device to keep the setup short.
3. In `photoApp/SwanHostSettings.swift`, set `shopDomain` (a placeholder) to your
   shop's id, and `userGender` and `userHeightCm` for the shopper.
4. Under Signing & Capabilities, replace the development team and bundle
   identifier with your own, pick the `photoApp Sandbox` scheme and your device, run. The project carries Swan's
   team id and the bundle id `com.ios.swan`, which will not sign for you.

### Sandbox and production builds

The project has two build configurations and a scheme for each, so the same
code makes both TestFlight builds:

| Scheme | Environment | Scan report | Example build |
|---|---|---|---|
| `photoApp Sandbox` | sandbox | posted, labelled sandbox | 1.0 (32) |
| `photoApp Production` | production | posted, labelled production | 1.0 (33) |

The package posts each scan's report by default, for both builds, and reads
the environment label off the page URL; `logs: false` in `SwanConfiguration`
(see `ViewController+Scanner.swift`) turns reports off. Pick the scheme to run
or archive; give each upload a new build number. Each
upload ends with two "Upload Symbols Failed" warnings for the MediaPipe
frameworks: Google ships them without debug-symbol files. The upload still
completes; only crash frames inside MediaPipe show as raw addresses. Both
builds are optimised. A Production build shows a warning until the production
values in `SwanEnvironment.swift` are filled in.

## What is in here

| Path | What it is |
|---|---|
| `photoApp/SwanHostSettings.swift` | The values to fill in: shop id, shopper gender and height, months back, the theme. The only file a host edits. |
| `photoApp/ViewController.swift` | The controller: sign-in, hosts the page, sends RENDER_COMPONENT, posts messages into the page. |
| `photoApp/ViewController+Bridge.swift` | What the page sends (scan start, thumbnails, picks, captures) and the flow's callbacks; `handleCallback` is where those arrive. |
| `photoApp/ViewController+Scanner.swift` | Creates the package's scanner and forwards what it emits into the page. The hook-up a host copies. |
| `photoApp/ViewController+WebKit.swift` | Camera permission, page load failures, the reload after a web process crash, the weak bridge proxy. |
| `photoApp/SwanEnvironment.swift` | The values that differ per build: page URL, session URL, key. |
| `photoApp/PrivacyInfo.xcprivacy` | Privacy manifest for the system APIs used. |
| `photoApp/SwanSession.swift` | Sample sign-in: mints a session token from your keys. Replace with your own auth. |
| `photoApp.xcodeproj` package dependency | `SwanGalleryPick` from `../ios-gallerypick-sdk`, product `SwanGalleryPick`. The package brings MediaPipe (exact 1.4.0) and the four models with it; add nothing for them. |
| `docs/` | Integration guide, text keys, controller notes and the changelog. |

`AppDelegate.swift`, `SceneDelegate.swift`, the storyboards and `Info.plist`
are a plain single-view app. Nothing in them is Swan-specific.

## Taking it into your app

Add the `SwanGalleryPick` package to your target (File → Add Package
Dependencies; the package README has the install snippet), link `PhotosUI`,
copy the privacy manifest, and present `ViewController` however your app
navigates, with `SwanSession` replaced by your own sign-in. The controller
shows the whole contract: create the scanner with the signed-in email and the
page URL, register its photo scheme handler on the web view, pass each page
message to the matching scanner call, and post what the scanner emits back
into the page. Every callback the flow reports arrives in
`handleCallback(_:_:)` in `ViewController+Bridge.swift`; replace each case with
your own handling.

What the controller does, what it is built from, how each piece is licensed
and what leaves the phone: `docs/GALLERY_PICK_IOS_CONTROLLER.md`. The page's
props, events and text keys: `docs/GALLERY_PICK.md` and
`docs/GALLERY_PICK_TEXT_CONFIG.md`.
