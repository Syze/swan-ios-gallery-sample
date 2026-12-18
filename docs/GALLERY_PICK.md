# GalleryPick — Integration Guide

**Why this exists:** a shopper builds their Muse from photos they already have.
No posed photoshoot, no standing against a wall in good light — they take one
selfie so we know who to look for, pick five pictures out of their own camera
roll, and the Muse is built from those.

It is the low-friction alternative to a guided body scan: most people can finish
it in under a minute, with photos they took months ago.

Mechanically: the component searches the photo library on the device, lets the
shopper pick the best matches, uploads only those, and builds the Muse.

Everything on screen is rendered by the Swan web component inside your WebView.
Your app supplies only what the browser cannot reach: the photo library, the
photo bytes, and the on-device analysis.

**Platform:** iOS 17+, inside a `WKWebView`. Matching is tuned on Vision's
FeaturePrint revision 2, which needs iOS 17.

---

## Contents

1. [What the user sees](#what-the-user-sees)
2. [Host app requirements](#host-app-requirements)
3. [What your app must implement](#what-your-app-must-implement)
4. [Rendering the component](#rendering-the-component)
5. [Component props](#component-props)
6. [Callbacks](#callbacks)
7. [When something fails](#when-something-fails)
8. [Message contract](#message-contract)
9. [Previewing a screen](#previewing-a-screen)
10. [Forcing a build result](#forcing-a-build-result)
11. [Theming](#theming)
12. [Customising the text](#customising-the-text)
13. [Sensitive content filtering](#sensitive-content-filtering)
14. [Known limitations](#known-limitations)
15. [Versions and release notes](#versions-and-release-notes)

---

## What the user sees

```
Intro ─> Gender* ─> Height** ─> How it works ─> Selfie ─> Selfies (1 of 3) ─> Fronts (2 of 3) ─> Sides (3 of 3) ─> Building ─> Preview
                                                             │                  │                  │
                                                             └─ guide + camera ─┴─ guide + camera ─┴─ guide + camera   (a type with no match)

 * skipped when userDetails.gender is supplied and is male or female
** skipped when userDetails.heightInCm is supplied and inside 152–213 cm (5'0"–7'0")
```

1. **Intro** — the "Create your Muse" screen: what the flow does, and Start.
2. **Gender** — which body the Muse is built from. **Skipped entirely** if you
   pass a usable `gender`. Worded as a shopping question rather than an identity
   one, because the value only selects a body model and a garment fit.
3. **Height** — collected in centimetres. **Skipped entirely** if you pass a
   usable `heightInCm` — see [Component props](#component-props).
4. **How the search works** — a grid of placeholder tiles in which one photo
   appears and is ticked, on a loop, with "Finding your photos happens on your
   phone." and a note that the phone will ask for photo access next. Behind
   `SHOW_LIBRARY_INTRO`; text keys `libraryIntroPage`.
5. **Selfie** — one photo, used only as the reference for matching. It never
   leaves the device. A face guide sits over the preview: an oval with one hint
   at a time ("Move closer", "Move your face to the center"), green when the
   face fits, and the button enables only then. Once green it stays green
   through small movements, so reaching for the button does not lose it. In a dark room the mask around
   the oval turns white to light the face, the hint asks for more light until
   the face fits, and the screen flashes white as the photo is taken. While the oval is green the screen also keeps two
   silent frames and sends them with the tapped one, so your app can match
   against the sharpest; the tapped frame is the selfie the user sees and
   uploads. If the guide cannot start, the plain
   camera is shown and the button enables anyway. Your app then checks the
   photo — one face, looking at the camera — and sends it back for a retake
   when it is not, with the reason shown on this screen.
6. **Searching** — your app scans the library. Matches stream in as they are
   found, straight into the first of the three picking screens. The scan walks
   the whole window — see [Scanning the window](#scanning-the-window).
7. **Selfies (1 of 3)** — "The clearest selfie is chosen." over a grid of the
   selfies found so far, filling as the scan runs, with the scan's progress bar
   and count in the footer. The tiles and Next are held until the scan ends
   (`SELFIE_STEP_WAITS_FOR_SCAN`); then Next enables as soon as one selfie is
   ticked. When the scan ends, the top-ranked photo
   of each type the Muse needs, **1 selfie, 2 front, 2 side**, is ticked for
   any slot the user has not filled (a selfie from Tier A, or with none the
   best Tier B selfie scoring 0.60 or more; the second front and side only
   from a different session), chosen from the verdicts the host sent with the
   matches; the rest of each grid follows by the host's `order` (its `score`
   from an older host), best first. Every pick, selfie, front or side, can be
   unticked and swapped for another of its type (`LOCK_PRESELECTED_BODY` off).
8. **Fronts (2 of 3)** — "Your best full body photos." over the fronts only,
   the same way; Next needs two ticked. **Sides (3 of 3)** — "Check these are
   you." over the sides (a three-quarter counts as a side); Continue needs two ticked and starts the
   upload and the build. Continue waits for the scan to end. Back goes to the previous screen; Back on
   the first starts over. Only a type the screen's slot is still short of can
   be ticked. Front and side shots must be full length; a selfie is exempt.
   Nothing uploads until Continue is tapped. The grid is
   two columns of rounded tiles, four to a screen, each photo shown whole and
   fading in as it loads; a ticked tile is outlined and shows a tick, no number.
9. **A type with no match** — once the scan has ended, a screen whose type was
   never found shows a guide instead of its grid: a good and a bad example
   ("A selfie / Just you, face clearly visible. / Nobody else in the frame.",
   "From the front", "From the side / Not facing the camera, not angled."),
   and a button that opens the camera for that type. The camera stays open
   between shots: a good shot fills its marker in the row above the preview, a
   wrong or unusable shot shows a notice, and once the type has what it needs
   the page returns to the same screen by itself with the shot ticked (Back
   does too, keeping the shots). Each photo is handed to your app **in memory
   only** — it is never written to the photo library — and comes back as an
   ordinary grid tile. Capped at 12 per run. A screen with some but not enough
   of its type keeps its grid, and its one button switches from Next to
   *Take it now — front* until the type has what it needs. With no
   match at all the user walks the three guides in turn: selfie, front, side.
   While the scan still runs an empty screen shows the progress bar, never the
   guide. Text keys `photoTypeGuidePage`.
10. **Load more photos** — shown only when the user granted **limited** photo
   access, on every screen and on a guide. It reopens the iOS picker so they
   can share more; the host reports what was added and the scan runs again,
   merging into the grids they already have; the screen they are on stays.
   While that pass runs the screen locks like the first scan: the progress bar
   and count show, tiles, Next and Continue are held (`LOAD_MORE_LOCKS_PICKER`).
   Photos judged by an earlier pass are not looked at again; their stored
   verdicts and scores are reused, so only the newly shared photos cost time.
   The pre-selection then fills only the slots still empty, from the new
   photos; a pick already ticked is never swapped.
11. **Building** — the photos upload, the Muse is requested, and a websocket
   reports progress until the build settles. The chosen photos slide past
   meanwhile; with the phone's Reduce Motion on, they fade one into the next
   instead.
12. **Preview** — the finished Muse's rendered views, in a carousel.

---

## Host app requirements

### Info.plist

| Key | Why |
|---|---|
| `NSPhotoLibraryUsageDescription` | **Required.** The scan reads the library. |
| `NSCameraUsageDescription` | **Required.** The selfie and camera fallback. |
| `PHPhotoLibraryPreventAutomaticLimitedAccessAlert` = YES | **Recommended.** Stops iOS's own "Select More Photos / Keep Current Selection" alert under limited access. The page has its own *Load more photos* button, and the system alert's picker could be up when that button asked for another, which ends the app. |

Missing either and iOS terminates the app on first access.

### Capabilities

| Capability | Required | Why |
|---|---|---|
| *Sensitive Content Analysis* | No | Filters explicit photos out of the results. Without it nothing is filtered — see [Sensitive content filtering](#sensitive-content-filtering). |

### WKWebView configuration

```swift
configuration.allowsInlineMediaPlayback = true
configuration.mediaTypesRequiringUserActionForPlayback = []
```

Without these the camera opens fullscreen and audio guidance is muted.

Your `WKUIDelegate` must grant media capture, or the selfie camera never opens:

```swift
func webView(_ webView: WKWebView,
             requestMediaCapturePermissionFor origin: WKSecurityOrigin,
             initiatedByFrame frame: WKFrameInfo,
             type: WKMediaCaptureType,
             decisionHandler: @escaping (WKPermissionDecision) -> Void) {
    decisionHandler(.grant)
}
```

### Bridge

The message handler **must** be registered under the name `swanBridge`:

```swift
contentController.add(BridgeProxy(target: self), name: "swanBridge")
```

Register it under any other name and no message from the web layer is ever
received — with no error on either side.

> Use a weak proxy, not `self`. `WKUserContentController` retains its handler
> strongly, which otherwise leaks the view controller, the WebView and a content
> process on every presentation.

### Serving

The SDK must be served over **https**. `getUserMedia` requires a secure context,
so the selfie screen cannot open the camera from an insecure origin.

The selfie screen asks the camera for a square (1280×1280); the photo screens
(capture and top-up) ask for upright 3:4 (1440×1920) so a full-length shot fits
head to feet. Android reads the two sides the other way round and answers that
request with a landscape 1920×1440 stream, so when a photo screen gets a
landscape stream it asks again with the sides swapped; the `[swan/camera]` log lines show the stream and
capture sizes.

### Photo delivery

Photos reach the page one of two ways. Both are supported; the page detects
which works and uses it.

- **Custom scheme** (`swan-photo://thumb?id=…`) — register a
  `WKURLSchemeHandler`. Works for `<img>` display only. Another scheme name
  goes in `config.photoScheme`.
- **Base64 over the bridge** — the fallback, used automatically when the scheme
  is blocked.

> `fetch("swan-photo://…")` is refused by WebKit before your handler is called.
> Custom schemes are not reachable from JavaScript, which is why photos for
> upload always travel over the bridge.

### Android host

The same page runs in an Android `WebView`; the page tells the platforms apart
by the bridge (see `config.platform`). The Android-only pieces, the WebView and
bridge setup, the permission guides, thumbnails and the sample app, are in
GALLERY_PICK_ANDROID.md. Everything else in this document applies to both.

---

## What your app must implement

**Read this before estimating.** The component renders every screen, but it has
no access to the photo library, the photo bytes, or any on-device vision. All of
that is native work in your app. The web layer cannot do any of it and will
simply wait if it is missing.

`native-samples/ios/ViewController.swift` is a complete, working implementation
of everything below — roughly 1,900 lines. **The intended path is to lift it and
adapt it**, not to rewrite it from this specification. It is the same code the
component was developed and tested against.

### Frameworks

| Framework | Used for |
|---|---|
| `Photos` / `PhotosUI` | Enumerating the library, fetching image data, the limited-access picker. **Link `PhotosUI` explicitly** (Link Binary With Libraries, or `-framework PhotosUI` in Other Linker Flags): the picker call is an extension on `PHPhotoLibrary` that Swift does not auto-link, and without the framework loaded the call throws `unrecognized selector` and ends the app. |
| `Vision` | Face detection, face feature prints, body-pose joints |
| `SensitiveContentAnalysis` | Filtering explicit photos (iOS 17+, optional) |
| `WebKit` | The WebView, the bridge, the custom photo scheme |

### The work, per message

| You receive | What your app has to do |
|---|---|
| `GALLERY_SCAN_START` | Request library authorisation. Enumerate assets in the window. For each: load the image, detect faces, reject anything without exactly one face of sufficient size, compute a feature print, compare it against the selfie's, check lower-body joints via body pose, optionally screen for sensitive content — then stream each match as `onGalleryMatchFound` and finish with `onGalleryScanComplete`. See [Scanning the window](#scanning-the-window). |
| `GALLERY_ANALYSE_PHOTO` | Classify one photo as `front`, `side` or `selfie`, and decide whether it is full length. This drives the coverage row — see [`onGalleryPhotoAnalysis`](#ongalleryphotoanalysis--read-this-one-carefully). |
| `GALLERY_THUMBNAILS` | Return a small JPEG data URI for one id. |
| `GALLERY_FULL_IMAGE` | Return one photo for upload — **its original file**, never a re-encode. See [Sending the original file](#sending-the-original-file). |
| `GALLERY_CAPTURE_PHOTO` | Hold a captured photo in memory, analyse it, and serve it by id afterwards. |
| `GALLERY_PICK_MORE` | Present `presentLimitedLibraryPicker`. |
| `GALLERY_RESET` / `GALLERY_CLEAR_CAPTURES` | Drop per-run state and held captures. |
| `OPEN_SETTINGS` | Open your app's settings page. |

### Things that are easy to get wrong

- **Stream matches as you find them.** The grid fills during the scan. Batching
  everything into `onGalleryScanComplete` leaves the user on an empty grid
  for the whole scan.
- **Scan off the main thread.** A few hundred assets through Vision will freeze
  the UI otherwise.
- **Never download the library to scan it,** or the scan stalls on network
  fetches. The one exception is bounded: iCloud-only photos whose thumbnail
  looks like a selfie or one standing person, a capped number per scan, the
  best thumbnails first.
- **Serve captured photos by id exactly like a `PHAsset`.** After
  `GALLERY_CAPTURE_PHOTO`, the same id comes back through `GALLERY_THUMBNAILS`
  and `GALLERY_FULL_IMAGE`, and the page does not know or care which kind it is.
- **Always reply.** Every request expects a response, including failures —
  `{ id, error }` is a valid answer and keeps the flow moving. Silence is the one
  thing that hangs it.

### Matching quality is yours to own

The reference implementation matches identity with
`VNGenerateImageFeaturePrint`, a general image-similarity descriptor. It works,
but it is not a face-identity model — see
[Known limitations](#known-limitations). If match precision matters to you, this
is the part to replace, and it is cleanly isolated in `matchPerson(in:asset:)`.

---

## Rendering the component

You do not write React. The page hosts every Swan component and renders whichever
one you name, with the props you send.

**1. Wait for `WEB_READY`.** The page sends it once it has mounted. Sending
`RENDER_COMPONENT` before this arrives does nothing.

**2. Reply with `RENDER_COMPONENT`.** Props go in as a dictionary:

```swift
sendToWeb([
    "type": "RENDER_COMPONENT",
    "componentName": "GalleryPick",
    "props": [
        "userDetails": [
            "email": session.email,
            "shopDomain": shopDomain,
            "gender": userGender,
            "heightInCm": userHeightCm,   // omit the key entirely if unknown
        ],
        "token": session.token,
        "monthsBack": 12,
        "config": theme,
    ],
])
```

`token` is a session token from `POST /auth/session`, minted by your backend
for the signed-in user. The reference host ships with `SwanSession.swift`, a
sign-in screen that obtains one itself on first launch and, while it is still
valid, offers that email with a Continue button and a way to sign in as someone
else. The page loads behind that screen and is rendered only once there is a
token. A shipped app replaces that screen with its own session.

> Omit `heightInCm` rather than sending `null` if you do not know it. The flow
> reads a missing key as "no height" and shows the ruler; a null it has to
> interpret is one more thing to get wrong.

**3. Receive every callback as `COMPONENT_CALLBACK`.** They do **not** arrive as
separate message types — all eight come through one envelope:

```json
{
  "type": "COMPONENT_CALLBACK",
  "callbackName": "onMuseEnd",
  "payload": { "status": "ready", "museId": "…", "data": "{…}" }
}
```

```swift
case "COMPONENT_CALLBACK":
    let name = payload["callbackName"] as? String ?? ""
    let result = payload["payload"] as? [String: Any] ?? [:]
    switch name {
    case "onComplete":  …
    case "onMuseEnd":   …
    default: break
    }
```

`callbackName` is exactly the prop name — `onComplete`,
`onRetry`, `onImageSelect`, `onLoadMore`, `onUploadStart`, `onUploadEnd`,
`onMuseStart`, `onMuseSocketOpen`, `onMuseEnd`, `onMuseSocketClose`, `onError`.

> The payload of a callback is **not** sensitive-free. `onComplete` carries
> presigned URLs and the user's email; `onMuseEnd` carries the whole build frame.
> Gate any logging of it — the reference host does, behind `debugBridgeLogging`.

---

## Component props

| Prop | Type | Default | Notes |
|---|---|---|---|
| `config` | `Config` | — | Theme **and** text. See [Customising the text](#customising-the-text). |
| `monthsBack` | `number` | `12` | How far back the scan reaches, in months. **Minimum 1, maximum 36.** See below. |
| `token` | `string` | — | Session token from `POST /auth/session`. **Required for the flow.** Without it nothing uploads, and Build my Muse shows an error naming what is missing (`onError` with `stage: "config"`). Not needed for `previewPhase`, `isSuccess` or `isError`. |
| `userDetails` | `GalleryUserDetails` | — | **Required for the flow.** Not needed for `previewPhase`, `isSuccess` or `isError`. See below. |

### `monthsBack`

Accepted range is **1 to 36 months**. Anything outside it is clamped rather than
rejected, and anything that is not a usable number falls back to 12:

| You pass | Scan uses |
|---|---|
| absent, `12` | 12 |
| `0`, `-3` | 1 |
| `600` | 36 |
| `6.4`, `"6"` | 6 |
| `null`, `""`, `"abc"` | 12 |

`0` is raised to 1 rather than honoured: a cutoff of "now" can never match
anything, so it is never a useful request.

> **The value you receive in `GALLERY_SCAN_START` is already clamped.** Do not add
> your own defaulting on top — if your host silently substitutes a different
> number, the scan and the analytics disagree about what was searched. Clamp
> defensively against a bad value if you like, but do not replace a valid one.

**A further pass may send more than the prop.** With full access, "Search more
photos" asks for six more months than the last pass once the host reports no
iCloud photo left, while a whole six months still fits under 36. So `GALLERY_SCAN_START` can carry a `monthsBack`
above the prop's value on a later pass; scan the number sent, do not re-clamp
it to the prop.

### `userDetails`

| Field | Required | Notes |
|---|---|---|
| `email` | **Yes** | The build-progress socket subscribes by address. Without it the build cannot be reported as finished. |
| `shopDomain` | **Yes** | Sent as `customerStoreUrl` on the build, and prefixes every analytics event. |
| `gender` | No | `male` or `female`. **Supply a usable one and the gender screen is skipped**; anything else, or absent, shows the screen and **the user's answer wins** — so the `gender` on `onComplete` is the authoritative one and may differ from what you passed. Matched case-insensitively and trimmed. Required by `POST /muse/build`, so if you omit it the user is always asked. |
| `heightInCm` | No | A height you already know. **Inside 152–213 cm (about 5'0"–7'0") the ruler screen is skipped** and this is what the Muse is built from. Outside it, or absent, the ruler is shown and **the user's answer wins** — so the `heightInCm` on `onComplete` is the authoritative one and may differ from what you passed. A string is tolerated. |

---

## Callbacks

All optional. Height is always centimetres.

| Callback | Fires when |
|---|---|
| `onImageSelect` | One photo selected or deselected in the picker. Fires for the user's taps and for the photos the flow selects itself (the starting selection after a scan, a photo just taken), which carry `auto: true`. Also carries the photo's `type`, `distance`, `score`, grid `rank` and score breakdown when the controller sent them. |
| `onLoadMore` | The user asked for more photos than the scan found. |
| `onUploadStart` | The chosen photos begin uploading. |
| `onUploadEnd` | One **file** finished uploading — per file, not per set, and for failures too. |
| `onMuseStart` | The Muse build is requested. |
| `onMuseSocketOpen` | The build socket connected. Carries `museId`. |
| `onMuseEnd` | The build socket answers — **success or failure**. |
| `onMuseSocketClose` | The build socket closed. Carries `code` (1000 a normal close, 1006 dropped with no close frame), `reason`, `wasClean`, and `early: true` when it closed before the build settled (then `onMuseEnd` reports a failure). |
| `onComplete` | The run finished successfully. `resumed: true`, with empty `assetIds` and `photoIds`, when the build was picked up after a page reload (see "Screen lock and background"). |
| `onRetry` | The user acted on the failure screen. |
| `onError` | Upload or build failed. |

```ts
onComplete({
  source: "library" | "camera",
  assetIds: string[],      // PHAsset.localIdentifier values you can resolve
  photoIds: string[],      // server ids from the upload — what POST /muse/build took
  heightInCm: number,
  gender?: "male" | "female",  // what it was built from — the user's answer wins
  email?: string,
  museId?: string,
  museStatus?: string,     // "ready", "skipped", or why it did not settle
  museImages?: string,     // JSON array of rendered view URLs — a string, see below
  resumed?: boolean,       // true when the build was picked up after a page reload; ids are then empty
})
```

```ts
onMuseEnd({
  source: "library" | "camera",
  status: "ready" | "failed",
  phase?: string,          // muse_completed | validation_failed | muse_failed
  message?: string,        // the service's own words
  data: string,            // the whole settling frame, as JSON
  museId?: string,
  heightInCm: number,
  gender?: "male" | "female",
  email?: string,
})
```

> **`onMuseEnd` is the only callback that fires for a failed build.** `onComplete`
> does not run when a build fails, so without this you see a Muse start and then
> silence. `data` is also the only place `missingRoles` and `rejectedPhotos` are
> readable.

> **When the socket cannot be trusted, the page asks `/user/profile`.** That is
> after 10 minutes with no final answer, when the socket drops or could not open,
> and when the app comes back to the foreground mid-wait. For this same `museId`,
> `isMuseGenerated: "success"` counts as finished: `onMuseEnd` reports `ready`
> with `data.via: "profile"` and the Muse images load as usual; `"failed"` shows
> the failure screen; `"in-progress"` (or no answer) reopens the socket and keeps
> waiting, for up to 20 minutes from the moment the server accepted the build.
> Events: `api_profile` (the request and its answer), `muse_profile_check` and one
> of `muse_profile_ready`, `muse_profile_failed`, `muse_profile_not_ready` or
> `muse_profile_check_failed`; `muse_socket_retry` each time the socket is
> reopened; `build_background` / `build_foreground` when the app left and came
> back mid-wait; `build_wait_exhausted` when the budget ran out.

```ts
onImageSelect({ assetId: string, selected: boolean, count: number, email?: string, auto?: true, type?, distance?, score?, rank?, scoreParts?, scorePenalties?, scoreFilter?, scoreInputs? })
onLoadMore({ path: "shared_library" | "older_photos", shown: number, selected: number, email? })
onUploadStart({ source, photoCount: number, photoIds: [], background?: boolean, heightInCm, gender?, email? })
onUploadEnd({ source, assetId, kind: "image" | "video", photoId?, uploaded: boolean, error?, original: boolean, background?, email? })
onMuseStart({ source, photoCount: number, photoIds: string[], heightInCm, gender?, email? })
onRetry({ kind, escalated: boolean, failedCount: number, email? })
onError({ stage: "photos" | "upload" | "muse" | "config", source, message: string, failedCount: number, email? })
```

**`onUploadEnd` fires more often than you may expect.** Photos go up one at a
time, so it is raised once per file rather than once per run — and a Live Photo
is two files, so a set of five can raise it seven or eight times. `kind` tells
the still from the paired video, `original` is false only for a photo taken in
the flow, and `uploaded: false` carries the reason a file did not make it.
Because the run stops at the first failure, you hear about every file that
worked before you hear about the one that did not.

> `museImages` and `data` are JSON **strings**, not arrays or objects. Every
> payload is serialised crossing the native bridge anyway, so handing you one
> value to parse beats a structure that has to survive two conversions.

### Callback order

A normal library run fires:

```
onImageSelect × n  ─>  onUploadStart  ─>  onUploadEnd × n  ─>  onMuseStart  ─>  onMuseEnd(ready)  ─>  onComplete
```

`onMuseSocketOpen` comes after `onMuseStart`, and `onMuseSocketClose` around
`onMuseEnd`; they bracket the build socket.

A failed build stops at `onMuseEnd(failed)`, followed by `onError`. **`onComplete`
never fires.** If you treat `onComplete` as "the run ended", a failed build looks
like the user vanished mid-flow.

`onUploadStart` can also fire early with `background: true` — the flow starts
uploading while the user is still picking, so the photos are already up by the
time Build is pressed. That one never leads to a build on its own.

---

## When something fails

There is one failure screen, used for two different situations. The user is not
returned to your app — the flow handles it and keeps going.

| Situation | What the user sees | Button | Result |
|---|---|---|---|
| Some photos would not upload | "Paused." | *Try again* | Re-attempts **only** the failed photos. `onRetry` with `escalated: false`. |
| The same photos failed twice | "Paused." | *Try again* | Back to the picker. `onRetry` with `escalated: true`. |
| The build failed or was refused | "We couldn't finish." plus **the service's own message** | *Retry* | Back to the picker. `onRetry` with `escalated: true`. |
| One photo is held by a build that has not finished | **No failure screen.** The user stays on the picker, that one tile is marked, and a message explains it | — | Register can answer `409 PHOTO_IN_USE` naming a single photo. The set is fine and the picker is full of alternatives, so that photo is dropped and the run continues. Rare — it needs an earlier build still in progress. The reference selfie is the exception: it is not a tile, so it takes the ordinary failure path. |

`escalated` is the field that matters: `false` means the same photos are being
re-attempted, `true` means the user has been moved somewhere else.

### After a failed build

The user lands back on the picker with their photos still there. What changes:

- **Photos the service rejected are deselected.** If the build frame carried
  `rejectedPhotos`, those ids are unselected and marked, and the user is told why
  on tapping one. **The mark is advice, not a lock** — tapping shows the reason
  and then selects the photo anyway. The service can be wrong, and a user left
  with nothing selectable has no way forward.
- **Photos claiming a role the build said was missing are deselected too.** If the
  frame carried `missingRoles`, every selected photo covering one of those roles
  is unselected and the coverage row empties with it, so the row cannot show a
  satisfied *Side* while the message says the set has no side photo. These are not
  marked — the service named a gap in the set and pointed at no photo — and can be
  picked straight back.
- **Successfully uploaded photos are not re-uploaded.** Their server ids are kept,
  so a second Build only uploads what is new. Photos never leave your app twice.
- **Nothing is cleared.** The selfie, the captures and the selection survive, so
  the user can adjust and retry rather than start over.

Everything above is cleared **only on a successful build** — the selection, the
selfie, the captured photos, the upload ids, the rejections. Your app is told to
clear too, via `GALLERY_RESET` and `GALLERY_CLEAR_CAPTURES`.

### What you should do

- Read `onMuseEnd`. It is the only signal that a build ended badly.
- `message` is written by the service and is already shown to the user — you do
  not need to display it again.
- `data` is the whole frame. Parse it if you want `rejectedPhotos` or
  `missingRoles`; ignore it otherwise.
- Do not tear down the WebView on `onError`. The user is still in the flow and can
  recover.

---

## Message contract

Both directions are JSON. Web to native goes through `swanBridge`; native to web
through `window.postMessage`.

> Send native to web with `callAsyncJavaScript` and an arguments dictionary, not
> a spliced string. U+2028 and U+2029 are legal in JSON but terminate a line in
> JavaScript source, so a spliced payload can throw a syntax error and vanish
> with no trace.

### Web sends

| Message | Payload | Your app must |
|---|---|---|
| `WEB_READY` | — | Reply `RENDER_COMPONENT` |
| `GALLERY_SCAN_START` | `{ referenceImage, referenceImages?, monthsBack, email? }` | Scan the window and stream results. `referenceImages` is the tapped frame plus up to two taken silently while the face fitted the oval, oldest first; pick the sharpest as the matching reference and ignore the rest. Absent from pages before 1.3.0 — use `referenceImage`. |
| `GALLERY_ANALYSE_PHOTO` | `{ assetId }` | Reply `onGalleryPhotoAnalysis` |
| `GALLERY_FULL_IMAGE` | `{ assetId }` | Reply `onGalleryFullImage`. One file per request — the page fetches, uploads and releases one at a time. An `assetId` ending `.mov` asks for a Live Photo's paired video |
| `GALLERY_THUMBNAILS` | `{ assetId }` | Reply `onGalleryThumbnails` |
| `GALLERY_CAPTURE_PHOTO` | `{ id, dataURI, shot }` | Hold in memory, reply `onGalleryPhotoAnalysis` with `captured: true` |
| `GALLERY_CLEAR_CAPTURES` | — | Drop every photo taken in this run |
| `GALLERY_PICK_MORE` | — | `presentLimitedLibraryPicker`, reply `onGalleryPickedMore`. Send `onGalleryPickMore` first: `opened`, or `blocked` with the reason when something is already presented (never present twice; that ends the app) |
| `GALLERY_RESET` | — | Drop all per-run state |
| `GALLERY_TOKEN_EXPIRED` | — | The session token was refused (401) during the build wait: mint a new session and send `RENDER_COMPONENT` again with it; the page retries the call once |
| `OPEN_SETTINGS` | — | `UIApplication.open(settings URL)` |
| `SCHEME_TEST_RESULT` | `{ ok }` | Log only |
| `WEB_LOG` | `{ text }` | Print — the only console on device |

`referenceImage` is the selfie as a JPEG data URI. It is the match reference and
must not be stored or transmitted.

### `GALLERY_CAPTURE_PHOTO` — required for the "Take it now" flow

Sent when the user photographs a missing angle from the picker.

```json
{ "id": "cap_1", "dataURI": "data:image/jpeg;base64,…", "shot": "side" }
```

Your app must:

1. Hold the bytes **in memory only**. Do not write to the photo library — the
   user did not ask for these in their camera roll, and the reference host keeps
   them in a lock-guarded in-memory store capped at 12.
2. Analyse the image as you would a library photo.
3. Reply `onGalleryPhotoAnalysis` with the same `id` as `assetId`, plus
   **`captured: true`**.
4. Serve it afterwards from `GALLERY_THUMBNAILS` and `GALLERY_FULL_IMAGE` by that
   id, exactly like a `PHAsset`.

`shot` is what the user was asked for. It is **advisory** — your analysis decides
what the photo actually counts as, and the page will discard it if the two
disagree.

`GALLERY_CLEAR_CAPTURES` is separate from `GALLERY_RESET` on purpose: `RESET` is
also sent at the start of every scan, and a user who takes a photo and then asks
iOS for more library photos has to keep it.

### Screen lock and background

The controller keeps the screen on from `onUploadStart` until `onMuseEnd`,
`onComplete` or `onError` (and on `GALLERY_RESET`), so a locked phone does not
suspend the page mid-build. If the page is suspended or reloaded anyway, the
build is not lost: the page remembers a build the server accepted (its `museId`,
start time and photo ids, for the page's session only) and, after a reload
inside the running app within 30 minutes, goes straight back to "Creating your
Muse" with the same photos, asks `/user/profile`, and then shows the preview,
keeps waiting, or shows the failure screen. Only the build wait is restored,
and only while the app stays open: closing the app forgets it, and a reload
before Build was tapped, or during the upload, starts the flow again. Nothing
is kept on the device. On a resumed build `onComplete` carries `resumed: true`
and empty ids, and the failure screen says so (`failedPage.resumedSubHeadingTitle`,
`resumedButtonText`) and starts the flow over; `onRetry` then carries
`resumed: true`, so an app can take over instead. Events:
`build_resumed`; `build_resume_set_aside` when a remembered build was ignored
(too old, or another account's).

A session token lives an hour, and a wait or a resume can cross that. When a
call during the wait is refused with 401, the page sends `GALLERY_TOKEN_EXPIRED`
and retries once with the token the next `RENDER_COMPONENT` brings (events:
`token_expired`, `token_renew_requested`, `token_renewed`,
`token_renew_failed`). Getting that token is your app's job: the sample mints a
new session on `GALLERY_TOKEN_EXPIRED`, and also when a page (re)loads with
under 50 minutes left on the token, but a shipped app does this with its own
token server.

### Your app sends

| Message | Payload |
|---|---|
| `RENDER_COMPONENT` | `{ componentName: "GalleryPick", props: { … } }` — see [Rendering the component](#rendering-the-component) |
| `onGalleryMatchFound` | `{ assetId, type, isFullBody, kneeUp?, cropped?, distance?, score?, tier?, usable?, outfit?, wideEyes?, order?, orderParts?, takenAt?, scoreParts?, scorePenalties?, scoreFilter?, scoreInputs?, scoreReasons?, scoreSignals?, dupGroup?, done, total }` — `type` is `selfie`, `front`, `side` or `three-quarter` (a body turned 30° to 45°, which fills a side slot; from hosts with the v2 sort); `kneeUp` is true for a head-to-knee photo, which the picker pre-selects only when no head-to-toe photo is left for the slot (the controllers send it for a side cut at the knee, `kneeLengthSidesEnabled`; fronts stay head to toe); `cropped` is true when the host shows and sends the photo as its crop (a group photo cut to the shopper), and the picker then draws a blurred fill behind it in its tile; `distance` is the host's match distance, lower is closer; `score` is the host's ranking of the photo for the Muse, higher is better: for a selfie the v2 score T (0–1, see GALLERY_PICK_SCORE.md), for a front, three-quarter or side the body score T (0–1, see GALLERY_PICK_SCORE.md), 0 when gated; `tier` is `A` or `B` on a selfie (Tier A at 0.70 and over, also Tier B when the eyes are under 90 px apart in the original) and on a front or side (Tier A at 0.60 and over, Tier B from 0.45), left out on a front or side under 0.45, gated, sitting, or whose torso width could not be read (reason `torso unread`; a true profile reads its depth instead, and a 45–70° side standing head to toe takes a neutral torso and Tier B at most, see GALLERY_PICK_IOS_CONTROLLER.md); `usable` (fronts and sides) is false under 0.45, when gated or with the torso unread, and the picker never pre-selects such a photo; `outfit` (fronts and sides) is `{ torso, legs }`, each the CIELAB mean `[L, a, b]` of that part of the clothing, either missing when it could not be read; `wideEyes` is true on a selfie with the eyes held wide or the brows raised; `order` is the host's order for the grid and the pre-selection, higher first: Tier A above every Tier B, and within Tier A the score with recency and, for selfies, the person's own choices (favourite, edited, kept from a burst); `takenAt` is the capture time in ms since 1970; `dupGroup` is shared by photos that repeat one shot. The picker sorts the grid by `order` when every photo carries it, else by `score`. It pre-selects the top photo of each type, one per `dupGroup`: a selfie from Tier A, or with none the best Tier B selfie at `score` 0.60 or more with `eyeSpacingPx` 90 or more, a selfie marked `wideEyes` only when no other is left, a front or side from Tier A (`score` 0.60 or more) and not marked `usable: false`, or with no Tier A left for the slot the best usable Tier B one, and the second front and the second side from a different session (at least an hour from the first by `takenAt`) or from the same session when the `outfit` colours differ by 20 or more; for a side slot a true `side` is taken before a `three-quarter` whenever one is available, with the session rule applied among the true sides (`PRESELECT_TRUE_SIDE_FIRST`); with none the slot stays empty. Once picked, a front or side stays selected, and a tap shows a short notice instead; a repeat of a shot already picked only when every photo of a new shot scores under 0.5 (fronts and sides) or no fresh Tier A selfie is left. Without `order`, `tier` or `takenAt` (an older host) it ranks by `score`, else the closest by `distance`, else the newest. Analytics only, sent with `score`: `scoreParts` is each signal 0–1 (for a selfie the six v2 groups `pose`, `light`, `gaze`, `expression`, `visibility`, `detail`; for a front or side `torso`, `legs`, `arms`, `openness`, `quality`), `scorePenalties` is sent only by a controller with the v2 scores switched off, `scoreFilter` is what set it to 0 (for a front or side `body under 400 px`, `blurred body`, `objects over N% of the body`, `loose garment`, `document`; for a selfie `sunglasses`, `hand over face`, `hand near face`, `face cut by the frame`, `blurred`, `eyes closed`, `one eye closed`, `document`, `head pitched` (past 12°), `head turned`, `head tilted` (roll 30° or more), `mouth open`, `teeth showing`, `looking away`, `looking up`, `looking down`, `camera below`, `camera above`, `too dark` (ISO 2500 and over), and, withdrawn at the end of the scan through `dropped`, `blurred against usual`, `exposure`, `too close`, `no camera data`, `cap or hat`, `scarf or high collar`, `hairline covered`, `jaw covered`, `face covered`), and `scoreInputs` is the raw readings the parts were worked out from (`yaw`, `pitch`, `roll` in degrees, `faceWidth` in pixels, `quality`, `brightness`, `clipped`, `backlight`, `blur`, `smile`, `jawOpen`, `blink`, `browUp`, `squint`, `eyeWide`, `teeth`, `pucker`, `funnel`, `press`, `browDown`, `sunglasses`, `cap`, `handOnFace`, `handNearFace`, `dressy`, `busy`; for a front or side also the body readings: `torsoRatio`, `thighL`/`thighR`, `shinL`/`shinR`, `armWidth`, per region `torsoFit`, `torsoOutline`, `torsoLight`, `torsoSkin` and the same for `legs` and `arms`, `capTorso`, `capLegs`, `capArms` when a garment capped a region, `objTorso`, `objLegs`, `objArms`, `objBody` as the share under objects, `kneeDrop`, `thighTilt`, `kneeAngle`, `torsoTilt`, `sitting`, `armsCrossed`, `handsHidden`, `legsCrossed`, `sharpness`, `bodyPx`; for a selfie also `cameraCm`, `irisPx`, `eyeSpacingPx` in the original's pixels, `focal35` in mm equivalent, `focalAssumed` and `cameraData` as 1 or 0, `mpPitch`, `mpYaw`, `mpRoll` (the MediaPipe face model's head angle in degrees, pitch positive when the camera looks up at the face; the pitch is the one the selfie gate and pose group use), `faceRatio` (nose to brow over nose to chin), `gazeUp`, `gazeDown`, `gazeSide`, `eyeYaw`, `eyePitch` (where the eyes point in the head, in degrees, yaw positive toward the image's right, pitch positive downward; logged only), `iso` and `exposureMs` (the camera's ISO and shutter time from the metadata; logged only), `faceDetail` (fine detail on the face, for the blur gate, which compares selfies taken with the camera within 60 cm), `lidGap` and `skinSideRatio` (eye openness and light evenness on the skin; logged only), `gazeRestYaw`, `gazeRestPitch` (the gaze resting point the selfie was measured from: the shopper's start-of-flow selfie, or the default), and `coverHairline`, `coverJaw`, `coverFace` 0–1 when the segmenter read the photo). For the score sheet: `scoreReasons` lists what held each part under 1 (for a selfie the lowest signal of each group, e.g. `camera 32 cm`; for a front or side the body's reasons and the outfit multiplier, e.g. `busy top ×0.80`); `scoreSignals` (selfies) maps each of the six groups to every signal behind it, `{ why, value, how }` with the value 0–1 and `how` the working behind it (the reading against its curve, e.g. `(37.8 − 25) ÷ (40 − 25) = 0.85`, or the line that capped it), the lowest setting the group and an empty list scoring 1; `orderParts` (Tier A) is `{ recency }` and on a selfie also `{ choices, personal }`, the pieces of `order`. A selfie sent a second time just before `onGalleryScanComplete` carries `rescored: true`: it was scored again from the shopper's own gaze resting point, and its values replace the first ones. The page passes them on in `onImageSelect`, and sends the selected photos' details to Swan's analytics (no photo ids, no images). |
| `onGalleryPhotoAccess` | `{ level, prompted }` — what the user granted for the photo library, sent once the host has asked and before any scan work: `level` is `"full"`, `"limited"` (Select Photos) or `"denied"`; `prompted` is true when the system prompt was shown this time, false when the answer was already on file. The page records it as the event `photo_access` and shows nothing. Absent from hosts that predate it |
| `onGalleryScanProgress` | `{ done, total }` — the bar. `total` is the photos in the window plus every iCloud download the host queued so far, `done` the photos checked plus the downloads settled (landed, rejected or given up), so the bar reaches 100% only when the last download is in. Older hosts count the local photos only, and the bar sits at 100% through the iCloud pass. |
| `onGalleryScanComplete` | `{ assetIds, dropped?, limited?, denied?, error?, access?, skipped?, summary? }` — `access` is the same `{ level, prompted }` as `onGalleryPhotoAccess`, so the scan report carries it; `dropped` names matches the host withdrew once the whole pass was scored; the page removes those tiles if it ever showed them. A host holds borderline matches back rather than streaming them, so in practice `assetIds` only adds tiles, appended after the streamed ones, and `dropped` names ids the page never saw. Absent from hosts that predate it. `skipped` is `{ inCloud, cloudSelfies, cloudFullLength, cloudDownloaded, cloudLeft, photosLeft, noImage }`, counts of what the scan could not look at (photos only in iCloud, how many of those looked like a selfie or a full-length photo from their thumbnail, how many were downloaded in full after a small copy confirmed one person, how many were left by the cap or still downloading when the wait after the local scan ran out, how many photos the pass did not walk at all because the per-pass cap of 3,000 new photos was reached; those are counted inside `cloudLeft` too). With full access, `cloudLeft` over 0 shows "Search more photos" (`SEARCH_MORE_ENABLED`). `summary` is the scan's whole tally as numbers: photos examined, each gate's count (no face, group, other people, an animal beside the shopper, face too small, not full body, no match, sensitive, unusable face, too large), the matcher's name and cut-off, the closest rejected distance and near misses, matches by type, the selfie frames chosen from, and timings. Counts only, no ids. Both are reported to analytics only; nothing is shown to the user. |
| `onGalleryPhotoAnalysis` | `{ assetId, type, isFullBody, captured?, error?, scoreFilter? }` — a captured photo the host's gates refuse comes back with `error: "unusable"` and `scoreFilter` naming the gate (e.g. `looking down`, `loose garment`); the page shows it in a notice and does not select the photo |
| `onGalleryFullImage` | `{ id, dataURI, original, hasVideo?, cropped? }` or `{ id, error }` — `cropped: true` says the host cut the shopper out of the photo and sent that (the iOS host also serves the photo's tile and full view as that crop, so the page shows it without any change; `SHOW_UPLOAD_CROP`, off, is the page-side reload for a host that crops only at upload) |
| `onGalleryThumbnails` | `{ thumbs: [{ id, dataURI }] }` |
| `onGalleryPickMore` | `{ state: "opened" \| "blocked", reason? }` — sent on every `GALLERY_PICK_MORE`: `opened` as the system picker is presented, `blocked` (`reason` `"already_presenting"`) when the host refused because another sheet or alert was still up. The page records the events `pick_more_opened` and `pick_more_blocked` and shows nothing. The counts ride on the scan summary as `pickMoreOpened` and `pickMoreBlocked` |
| `onGalleryPickedMore` | `{ added }` — only when the user actually shared more |
| `onGalleryScanReportStored` | `{ id, photos }` — after Swan's scan ingest stored the scan report (builds whose `SwanEnvironment` posts one); the page records it as the PostHog event `<shopDomain>/gallery/scan_report_stored` and nothing else |

### `onGalleryPhotoAnalysis` — read this one carefully

Sent in reply to `GALLERY_ANALYSE_PHOTO` (user tapped a photo) and to
`GALLERY_CAPTURE_PHOTO` (user took one). It drives the coverage row and the Build
button.

```json
{ "assetId": "…/L0/001", "type": "front", "isFullBody": true }
```

| Field | Values | Effect |
|---|---|---|
| `type` | `"front"` \| `"side"` \| `"selfie"` \| `"unknown"` | Fills that coverage slot |

> **Send the same `type` and `isFullBody` on `onGalleryMatchFound`.** Your scan
> has already worked them out to decide the photo matched, and sending them lets
> the picker choose a starting selection without asking about every photo. Omit
> them and the flow still works — it falls back to asking on tap.
| `isFullBody` | `boolean` | **Required** for `front` and `side`. A selfie is exempt. |
| `captured` | `boolean` | `true` only in reply to `GALLERY_CAPTURE_PHOTO` |
| `otherPeople` | `boolean` | Optional. `true` when anyone besides the user is in the photo — **rejected**, whatever the other fields say. Absent means no |

A photo fills **exactly one** slot. The selection needs **1 selfie, 2 front and
2 side** before Build enables.

A reply of `type: "unknown"`, or `{ assetId, error }`, or `otherPeople: true`, or a
`front`/`side` without `isFullBody: true`, **deselects the photo** and tells the user why.

> Omitting `type` has the same effect as `"unknown"`. A host that replies only
> `{ assetId, isFullBody: true }` will have every photo rejected and the Build
> button will never enable.

> There is no `full_length` slot. Front and side shots must be full length
> already, so a separate marker would fill on the first pick and never mean
> anything. It is still sent to the server as a role.

### Scanning the window

A scan walks the **whole window** in one pass — every photo inside `monthsBack`,
newest first — and streams each match as it finds it. There is no cursor, no
early stop and no cap.

Streaming is what makes the wait bearable: the grid fills from the first match
rather than at the end, so the user starts choosing while the scan is still
running. The picker shows from the moment the scan starts, with skeleton tiles until the first visible photo arrives. Report progress with `onGalleryScanProgress` so the screen can show it,
and count iCloud downloads into it: queue one, add one to `total`; settle one,
add one to `done`. Otherwise the bar reaches 100% while downloads still run and
the picker stays locked with nothing to show for it. Once `done` reaches `total`
and scan complete has not arrived, the picker swaps the count for "Checking the
photos found…" and a sweeping bar, as the host is still running its end-of-scan
checks. The options row shows from the start of the scan,
with empty bars, rather than with the first match.

**Under limited access, ignore the date window entirely.** PhotoKit only returns
the subset the user hand-picked, so the set is already bounded by their own
choice and a date range bounds nothing on top of it — all it does is discard
photos they went out of their way to share. Someone who shares forty shots, half
of them from a holiday two years ago, would otherwise have the scan look at the
recent handful, match nobody, and be sent to the camera with the rest never
opened.

**Send the analysis with the match.** `onGalleryMatchFound` takes `type`,
`isFullBody` and `distance` alongside the id, and the scan has already worked
all three out — the face-to-frame ratio, the yaw and the joint count come from
the match gates, the distance from the matcher. Sending them means the picker
knows what every photo is before anything is tapped, can pre-select the closest
photo of each type the moment the scan ends, and a tap never has to wait for
`GALLERY_ANALYSE_PHOTO` to answer. A match sent only in the final `assetIds`
has no verdict, so it is shown but never pre-selected.

**Caching pays for itself here.** The scan already computes everything
`GALLERY_ANALYSE_PHOTO` needs — the face observations, the face-to-frame ratio
and the joint count are all produced by the match gates. Storing the verdict per
asset id turns the later tap into a dictionary lookup instead of a second photo
load and two more Vision passes, and guarantees a photo counted as `side` while
deciding when to stop cannot come back `front` when the user taps it.

### Sending the original file

**Send the camera's own file — and nothing else.** The build service reads depth
and detail out of an original and gets neither from a re-encode. The loss is the
*decode*, not the scale: `PHImageManager` hands back a decoded bitmap, with the
file container, its EXIF and any depth auxiliary data already gone, so asking it
for original dimensions does not help. **There is no rendered fallback**: a photo
goes as its original or not at all.

> **One exception, in the iOS reference host since 1.3.30:** a
> front or side with other people in it, scored from the shopper's crop, goes up as
> that crop, as a JPEG that keeps the file's camera metadata but not its depth
> data, with `original: false`. The host decides the crop box during the scan and serves
> the tile and the full view already cropped, so the page shows the same picture it
> uploads without any change of its own. See GALLERY_PICK_IOS_CONTROLLER.md.

`PHAssetResource` is the only route to the bytes:

```swift
PHAssetResource.assetResources(for: asset)          // .photo, and .pairedVideo for a Live Photo
PHAssetResourceManager.default().requestData(for:)  // streams the file
```

**Cap what you will carry, and abort mid-stream.** `requestData` delivers chunks;
keep a running total and cancel the read the moment it crosses your limit. A 75MB
ProRAW then costs the cap rather than the file. The reference host uses **10MB per
file**, measured separately for the still and its paired video.

> **What it costs in the page.** The cap is on *file* bytes; what crosses the
> bridge is base64, so a 10MB file is 13.3MB as a string, plus a ~10MB Blob while
> that string is still alive. The page fetches and releases **one photo at a
> time**, which is what keeps that peak to a single photo.

**Hide what cannot be sent, during the scan.** No public API gives a file's size
without reading it, so the reference host counts a matched photo's original as it
streams, keeping none of it, before the match reaches the grid:

- **On the phone:** counted from the local file. Over 10MB is hidden.
- **Only in iCloud:** downloaded just far enough to size it, with a 10s limit.
  That is the matched photos only, never the library.
- **Low Data Mode on** (`NWPath.isConstrained`): sized the same way.
- **Unreadable, or not downloaded in time:** hidden. With no fallback it could
  not be uploaded.

iOS may keep a downloaded original in the Photos library, as it does for any app
that opens one. It is not stored in your app, iOS clears it when it needs the
space, and the upload reads it again without a second download.

**Give the upload read a deadline.** The picked photos are read again with the
network allowed. The reference host waits 20s — inside the page's own 30s deadline —
then replies `{ id, error }`, and the page counts the photo as failed.

**Declare the real content type.** An original HEIC is `image/heic`, not
`image/jpeg`; the presigned PUT signs for whatever you say, so a wrong type fails
the upload. Set `original: true` on the reply. Only a photo taken inside the flow
is a JPEG with `original: false`.

### Live Photos — the paired video

**A Live Photo is two files.** iOS stores a HEIC still and a MOV video, and the
Photos framework hands them over as separate resources, so they upload as two
objects.

**Say so on the still's reply.** When the asset is a Live Photo, add
`hasVideo: true`. The page then asks for the second half in its own
`GALLERY_FULL_IMAGE` request, under the still's id plus `.mov`:

```
AD022AEB-AEF9-483C-B627-AAD7317C6B38/L0/001        ← the still
AD022AEB-AEF9-483C-B627-AAD7317C6B38/L0/001.mov    ← the paired video
```

**Strip the suffix to know which half is wanted.** A `PHAsset.localIdentifier` is
a UUID plus `/L0/001` — hyphens and slashes, never a dot — so a trailing `.mov`
is unambiguous. Read the `.pairedVideo` resource and reply with a
`data:video/quicktime;base64,…` URI.

**Two separate requests, on purpose.** A 3MB still and a 5MB video in one reply
would be 8MB alive at once, which is exactly what fetching one photo at a time
exists to avoid.

**The video is best-effort.** It is fetched and uploaded *after* every still is
safely up, it is never added to the build's `photoIds`, and a failure costs the
motion rather than the Muse. A video over the 10MB cap — rare, since they run
about 3 seconds and 2–5MB — is skipped and the still goes alone. The scan does not
size videos.

> **Worth saying out loud in your UI.** A Live Photo records 1.5 seconds either
> side of the shutter, **with audio**. That is materially more than "a photo", and
> a user who has been told nothing leaves the photo library has not agreed to it.

### `onGalleryScanComplete` error values

| Field | Meaning | User lands on |
|---|---|---|
| `error: "no-face-in-selfie"` | No face in the reference | Selfie screen, retake |
| `error: "several-faces-in-selfie"` | Another person in the selfie, at least a quarter the size of the main face | Selfie screen, retake |
| `error: "selfie-not-frontal"` | Head turned more than 20° or tilted more than 15° (25° before 1.3.4) | Selfie screen, retake |
| `error: "no-reference"` | Reference could not be decoded | Selfie screen |
| `denied: true` | Photo library access refused | A step guide to Settings (search for the app › Photos › Full Access), with *Open Settings* |
| `limited: true` | Only selected photos shared | Picker, with an *Add more photos* button that sends `GALLERY_PICK_MORE` |
| `assetIds: []` | Scan ran, found nothing | Camera fallback |

`candidates` is the set of photos that were eligible but did not match. Send it
if you have it; it is not required.

---

## Previewing a screen

Sometimes you want to *look* at a screen — a design review, a demo, a screenshot
— without a photo library, a token or a real scan.

```swift
"props": ["isSuccess": true]          // the finished-Muse screen
"props": ["isError": true]            // the failure screen
"props": ["previewPhase": "height"]   // any one screen

// the camera-blocked overlay, on whichever camera screen you preview
"props": ["previewPhase": "cameraBlocked", "previewCameraBlocked": "busy"]
```

The same two flags BodyScan and FaceScan take, so a host that knows one knows all
three. `previewPhase` reaches the screens those two cannot, and wins if both are
given:

`intro` · `gender` · `height` · `libraryIntro` · `libraryBlocked` · `cameraBlocked` ·
`results` · `pickerSelfie` · `pickerFront` · `pickerSide` · `guideSelfie` ·
`guideFront` · `guideSide` · `building` · `failed` · `preview`

This is a shorter list than the flow's own screens, on purpose — **nothing in it
opens a camera, reaches your app, or needs data of its own.** `selfie`, `capture`
and `topup` are left out because they start a live stream, and `topup` renders
nothing anyway since nothing tells it which shot to ask for; `searching` is a
progress bar with no progress behind it; and `complete` draws the same picker as
`results`. The three `picker*` names draw one of the per-type screens with
skeleton tiles, and the three `guide*` names its guide (`results` draws the
selfie screen).

While any of them is set:

- **No message reaches your app** — nothing asks you to scan a library for a
  screenshot.
- **No analytics are recorded**, including the page view. A review does not enter
  the funnel.
- **`userDetails` and `token` are not needed.**
- Buttons that would navigate to a screen built from data a preview does not have
  — *Done* on the preview, *Retry* on the failure screen — fire your callback and
  leave the screen where it is. Everything else behaves: the ruler drags.

`isSuccess` with no Muse shows the carousel's placeholder slides, which is the
screen as a shopper sees it mid-load.

### The camera-blocked screen

`cameraBlocked` is the one entry that is not a phase of the flow — in a real run
it replaces the camera screen when the camera will not open. Asked for here it
draws that screen with **no camera opened**. It is a step guide to Settings
(search for the app › Camera on) with *Open Settings*; the camera-busy variant
has no Settings path and offers *Try again* instead.

`previewCameraBlocked` picks which of the three variants of `cameraBlockedPage`
to show, and defaults to `"denied"`:

```swift
"props": ["previewPhase": "cameraBlocked"]                              // denied
"props": ["previewPhase": "cameraBlocked", "previewCameraBlocked": "busy"]
"props": ["previewPhase": "cameraBlocked", "previewCameraBlocked": "unknown"]
```

`building` and `failed` draw placeholder cards when there are no photos behind
them, so both render on their own.

---

## Forcing a build result

The build service can be asked for a named answer instead of the one your photos
would really produce:

```swift
"props": ["mockScenario": "reject_all"]
```

| Value | What the build answers |
|---|---|
| `success` | A finished Muse |
| `fail_final` | The build failed |
| `reject_all` | Every photo refused, with a reason each |
| `missing_side` | The set is short a side shot |

**Omit the field** and the service uses its own default: it reads the roles the
photos registered with and answers `missing_side` when none claims `side`,
`success` otherwise. That is the only correct setting for a shipped build.

Unlike the preview props, this **runs the real flow** — a real scan, real photos,
a real upload. Only the build's answer is faked. That is the only way to reach
the failure screens, which are otherwise unreachable on demand.

> **Not for production.** Left set, every Muse your users build returns a canned
> result. Omit it and the field is left off the request entirely, which is the
> only correct setting for a shipped build.

`missing_side` deliberately shows a **generic** failure. The service names a gap
in the set rather than a photo, so there is nothing to mark on screen — the user
sees the service's own message. Not a bug.

---

## Theming

`config` carries both the look and the wording. Everything in it is optional —
anything you leave out keeps the gallery's own styling.

```json
{
  "style": {
    "base": {
      "backgroundColor": "#FFF8F0",
      "baseTextColor": "#101828",
      "baseFontFamily": "Georgia, serif",
      "baseFontSize": "17px",
      "brandColor": "#E5006D",
      "primaryColor": "#00A37A",
      "secondaryColor": "#E3D5C8"
    },
    "heading":    { "headingColor": "#101828", "headingFontFamily": "…", "headingFontSize": "26px", "headingFontWeight": "700" },
    "subheading": { "subheadingColor": "#475467", "subheadingFontFamily": "…", "subheadingFontSize": "13px", "subheadingFontWeight": "500" },
    "button":     { "buttonBackground": "#101828", "buttonTextColor": "#FFFFFF", "buttonFontSize": "16px",
                    "buttonFontWeight": "600", "buttonFontFamily": "…", "buttonBorderRadius": "14px",
                    "buttonDisabledBackground": "#B0A6C4", "buttonDisabledTextColor": "#FFF3F8" }
  },
  "logo": "https://…/logo.svg",
  "appName": "Your Brand",
  "content": { "galleryPick": { … } }
}
```

| Key | Effect |
|---|---|
| `style.base` | Page background, body text, the base font, and the three brand colours |
| `style.heading` / `style.subheading` | The two text levels on every screen |
| `style.button` | Primary buttons, including their **disabled** state — the Build button spends most of its life disabled, so set those two. Left out, buttons are 16px semi-bold (`buttonFontSize` `"16px"`, `buttonFontWeight` `"600"`), as on the design; the picker's bottom-bar button stays 15px |
| `logo` | Shown in the flow's header |
| `appName` | Written into the camera-off and photo-access-off guides ("Search for {appName} in Settings") and drawn into their Settings mock. Send the app's Home Screen name. Defaults to "this app" |
| `platform` | `"ios"` or `"android"`. Picks the permission guides' wording and drawings, and is sent as the build's `requestSource` and on every analytics event. Optional: left out, the page reads the bridge it finds (`webkit.messageHandlers.swanBridge` is iOS, `window.swanBridge` is Android), then the user agent, and assumes iOS |
| `photoScheme` | The URL scheme your app serves library thumbnails on, `<scheme>://thumb?id=…`. Defaults to `swan-photo`. Only a host that cannot register that scheme needs it |
| `content` | Wording — see below |

Values are CSS strings, passed through as-is. `"16px"` works; `16` does not.

The same `style` object is understood by the other Swan components, so one theme
covers the whole SDK.

---

## Customising the text

Every user-visible string can be replaced through `config.content.galleryPick`,
grouped by the screen it appears on. Send one group, one name, or nothing —
anything you leave out keeps its default, so a partial override is always safe.

```json
{
  "content": {
    "galleryPick": {
      "introPage":   { "headingTitle": "Create your Muse.", "buttonText": "Start" },
      "pickerPage":  { "buttonText": "Build my Muse", "takePhotoButtonText": "Take it now" }
    }
  }
}
```

The groups, in the order the user meets them:

| Group | Screen |
|---|---|
| `common` | Buttons and notes shared across screens |
| `introPage` | The "Create your Muse" screen that opens the flow |
| `genderPage` | Which body to build |
| `heightPage` | The ruler |
| `selfiePage` | The reference selfie |
| `searchingPage` | Shown while your app scans |
| `pickerPage` | The photo grid, and the three per-type screens |
| `photoTypeGuidePage` | A photo type the search did not find: the examples and the camera button. `typeGuidePage`, its name before 1.3.42, is still read as this group |
| `topUpCameraPage` | The "Take it now" camera, several shots per visit. `topUpPage`, its name before 1.3.42, is still read as this group |
| `buildingPage` | Shown while the Muse builds |
| `previewPage` | The finished carousel |
| `failedPage` | Upload interrupted, and build failed |
| `libraryBlockedPage` | Photo access refused: the step guide to Settings |
| `cameraBlockedPage` | Camera would not open: the step guide, worded by reason |

A misspelled group or name is **ignored silently** — the default renders and
nothing indicates why. The component logs
`[GalleryPick] Unknown content name "…" — ignored.` to the web console for
exactly this case, which on device reaches you through `WEB_LOG`.

Structural labels (the coverage chips, height units), live counters and anything
the backend writes are not overridable.

The groups and names below are **accepted but not shown** in the current build, so
setting them changes nothing on screen. They stay in the component for the switches
that bring their screens back.

| Accepted, not shown | Why |
|---|---|
| `landingPage` | The landing screen is off (`SHOW_LANDING`); the flow opens on the intro |
| `capturePage` | There is no five-shot camera fallback; a type with no match shows its guide. `capturePage.buttonText` is still the camera button on the top-up screen |
| `pickerPage.headingTitle`, `subHeadingTitle`, `buttonText`, `takePhotoButtonText` | The one-grid picker; the per-type screens use the `*Step*` names, `nextButtonText`, `continueButtonText` and the plus menu |
| `pickerPage.scanning*` | The ring carries the scan (`RING_SCAN_PROGRESS`); the old scan heading and footer lines are not rendered |
| `pickerPage.picks*`, `picked*`, `lockedPickNotice` | The "Picked for you" row (`PICKS_ROW_ENABLED`) and locked picks (`LOCK_PRESELECTED_BODY`) are off |
| `searchingPage.progressPostText` | Empty by default; shows after the count if set |
| `selfiePage.captionText`, `guidePosition`, `guidePerfect` | The full-screen selfie's pill has its own lines (`captionFaceCamera`, `captionHoldStill`, …) |

---

## Sensitive content filtering

Matched photos are screened on-device with Apple's
[SensitiveContentAnalysis](https://developer.apple.com/documentation/sensitivecontentanalysis)
framework before their ids are sent to the web layer. A photo the classifier
flags is never streamed, never appears in the grid, and is not included in the
completion message.

This is implemented in the reference host — see `isSensitiveContent(_:)` in
`ViewController.swift`. **You must add the entitlement below for it to do
anything.**

**This is best-effort and cannot be relied upon.** It runs only when *all* of the
following hold:

1. **iOS 17.0 or later.** Older devices are not filtered.
2. **The `com.apple.developer.sensitivecontentanalysis.client` entitlement**
   (Xcode capability: *Sensitive Content Analysis*) is on your app. The Swan SDK
   cannot add this for you.
3. **The user has Sensitive Content Warning enabled** in
   Settings › Privacy & Security. This is **off by default** on adult accounts,
   and there is no API to request it or prompt for it.

When any of these is missing, `SCSensitivityAnalyzer().analysisPolicy` returns
`.disabled` and **no photo is filtered** — silently, with no error anywhere.

The reference host prints the policy at the start of every scan so you can tell
a clean library from an inactive filter. On the first run, look for one of:

```
🚫 sensitivity filter: on (simpleInterventions)
🚫 sensitivity filter: OFF — no entitlement, or Sensitive Content Warning is off in Settings
🚫 sensitivity filter: OFF (needs iOS 17)
```

The scan summary then reports how many photos it removed:

```
no match    41
sensitive   2   (matched, then filtered)
MATCHED     9
```

Read those two together. `sensitive 0` with the filter `on` means a clean
library; `sensitive 0` with the filter `OFF` means nothing was checked.

### Behaviour

| Analyser result | Photo |
|---|---|
| Sensitive | **Skipped** |
| Not sensitive | Shown |
| Threw an error | Shown |
| Unavailable (see above) | Shown |

Only an explicit positive removes a photo. Everything else — an analysis that
failed, an unentitled app, an older device, a user who never turned the setting
on — lets the photo through. The rule is deliberately fail-open: the check is
best-effort, and a filter that empties the grid whenever it cannot run is worse
than no filter at all. The cost is that a photo whose analysis errors is shown
unfiltered.

The check runs **after** a photo has matched, not before — a handful of
classifier passes per scan rather than one for every asset in the library. A
rejected photo is also kept out of the `candidates` list on
`onGalleryScanComplete`, so it cannot return through that route.

The user is not told a photo was removed. There is no message and no placeholder
tile; the photo simply is not there.

If filtering must be guaranteed rather than best-effort, it has to happen
somewhere you control — server-side during the Muse build, or with a bundled
model.

---

## Known limitations

**Matching accuracy.** Identity matching uses `VNGenerateImageFeaturePrint`,
which is a general image-similarity descriptor rather than a face-identity
embedding. It partly encodes lighting, hair and background, so photos of other
people can appear in the results. Measured AUC on a labelled set was 0.64
(0.50 is chance). The eligibility gates — one face, minimum face size, lower body
visible — do most of the filtering; the distance threshold does comparatively
little. The selfie guide and the host's own selfie checks (one face, frontal)
keep the reference sharp, which moves every score in the right direction. A
bundled CoreML face-identity model is the fix, and is not yet included.

**iCloud-only photos.** The scan does not download the library. For a photo whose
full version is only in iCloud, the phone keeps a 120px thumbnail; when that
thumbnail shows one face filling the frame, or one person at least 0.4 of the
frame tall, the photo is a candidate. A refused thumbnail is noted in the scan
report with what the test saw (nobody, several people, a person under the line). A 30KB copy is fetched first to confirm one
person; then the photo itself, 1536px for a selfie or 2560px for a standing
shot, and it is scanned like any other photo. Downloads run during the local
pass, six at a time on Wi-Fi and three on mobile data, up to 200 per scan on
either, Low Data Mode included. The cap goes to the best thumbnails first: a
selfie or a person at least 0.6 of the frame tall starts at once, a shorter
person waits for the local pass to end and starts tallest first in the room
left (`cloudStrongFirst`). After three small copies in a row time out or fail,
no more start, the queued ones are dropped and the scan ends without waiting
(`cloudSlowLinkEnabled`). Otherwise the scan waits 30s after the local pass
for the rest, and up to 90s while a photo the small copy confirmed is still
coming down. That 90s is a hard stop: past it nothing more is fetched, not even
the bigger copy a small face would otherwise get (`cloudHardStop`). The small
copy also says front, side or unsure from the shoulders and face angle, and full
copies are fetched by need: sides first while sides are short, clear fronts
last or not at all once ten are in (`cloudTypeFromPreview`; a further pass
fetches them, `cloudFrontFetchOnFurtherPass`). A match from the
last scan for the email is sent again without a download when the store's face
vectors still match the selfie (`cloudReplayMatches`), so a further pass
("Search more photos") spends its time on the photos left. Every other iCloud-only photo is skipped. A
photo the cap or the link left is tried again next scan; one a download judged
is decided from the scan store without another download. All of it is counted
and logged.

**Limited photo access.** If the user shares only selected photos, only those are
scanned. A small result count is expected, not a fault.

**"Take it now" photos cross to the host** via `GALLERY_CAPTURE_PHOTO` — in memory,
never to the library.

**Captured photos do not survive the app.** The in-memory store is cleared on
`GALLERY_CLEAR_CAPTURES` and on deallocation. A backgrounded app whose web
content process is killed loses them, and the user has to retake. A build that
was already accepted is resumed after such a reload (see "Screen lock and
background"), but its photos are gone with it, so its Retry can only start over.

**Orphaned uploads.** Photos uploaded for a build that then fails are not
deleted server-side; there is no delete endpoint yet.

---

## Versions and release notes

Every release has its own address, for example
`https://swan-mobile-web-component.swan.so/v1.1.0/index.html`.

- **A published version never changes.** An app pointed at `/v1.1.0/index.html`
  keeps getting exactly that release until you point it at a newer one.
- **`https://swan-mobile-web-component.swan.so/` always serves the latest
  release.**
- **To pin a version, set `sdkURL` in `ViewController.swift`:**

  ```swift
  let sdkURL = URL(string: "https://swan-mobile-web-component.swan.so/v1.1.0/index.html")!
  ```

- **The page reports its version** in the `WEB_READY` message (`version`), and the
  reference host logs it.
- **Each release says whether `ViewController.swift` needs updating.**

### 1.3.48 — 17 December 2026

**Controller:** update needed: take `GallerySettings.swift`, `ViewController.swift`,
`FaceVision.swift`, `GalleryPhotos.swift`, `GalleryScan.swift`, `LibraryScan.swift`,
`MuseScore.swift`, `BodyScore.swift`, `BodyObjects.swift`, `GroupCrop.swift` and
`ScanStore.swift`.

- **54 settled controller switches baked in.** The gates, reads and scores that
  have been on for weeks are no longer behind constants; the span and foot-room
  body checks and the Low Data Mode skip are removed with them. No behaviour
  change; the scan rules version stays 15. See `CHANGELOG.md` for the list.

- **"Search more photos" fetches the fronts the first pass left.** Once ten
  fronts are in, further clear fronts stay in iCloud unfetched but counted as
  left, so the button stayed and each tap ran an empty pass. A further pass for
  the same selfie now fetches them (`cloudFrontFetchOnFurtherPass`).
- **33 settled page switches baked in.** The one-grid picker and the five-shot
  camera fallback are removed along with their events; the three per-type
  screens, the guides and the rest of the current behaviour are no longer
  behind constants. No behaviour change; see `CHANGELOG.md` for the list.
- **The full-access guide holds still, and holds through "Search more".** Its
  two boxes are plain grey (`GUIDE_BOXES_STATIC`); a pass started from the
  guide runs behind the guide, which gives way to the grid only once a photo of
  the type arrives (`GUIDE_STAYS_ON_SEARCH_MORE`).
- **A face just under the floor on a reduced phone copy is read from iCloud.**
  With Optimise iPhone Storage on, the phone's reduced copy answers the scan
  render and nothing bigger is on the phone; the scan now fetches the bigger
  copy from iCloud as it does for an iCloud-loaded photo, under the same caps
  (`cloudLargerForPhoneCopy`); the summary counts them in
  `cloudLargerPhoneCopy`, also a field on `scan_complete`. Stored "face too
  small" verdicts are judged again once (scan store rules version 15).
- **Limited access scans every shared photo.** Every iCloud-only photo the user
  shared is downloaded and judged, past the thumbnail test and an earlier
  scan's thumbnail verdict (`limitedDownloadsAll`); iOS gives no thumbnail for
  such a photo, so a hand-picked set of iCloud photos found nothing.
- **Small faces on iCloud photos get the larger copy.** The head-crop retry
  fetches the larger copy from iCloud when the original clears the 120 px
  floor (`headCropLargerFromCloud`), and the larger copy is sized by the short
  side so a portrait photo's face clears it (`largerCopyBySide`).
- **At most 3,000 new photos per pass.** The local pass walks the newest 3,000
  photos the scan store has not judged yet, plus every photo it has, and counts
  the rest as left (`scanPhotoCap`), so "Search more photos" shows and the next
  pass continues into them. `skipped` gains `photosLeft`, also counted inside
  `cloudLeft`.
- **Scan reports say where the time went.** `summary` gains pass, wait and
  store-write timings, the network type and the phone's memory, thermal,
  low-power and free-disk state; the report's `checks` gain a memory trace and the ten slowest photos,
  and each trail entry how long its checks took.

### 1.3.47 — 15 December 2026

**Controller:** update needed. MediaPipe now comes from Google's Swift package
(`https://github.com/google-ai-edge/mediapipe`, exact version 1.4.0, product
`MediaPipeTasksVision`) instead of the deprecated CocoaPod, whose targets
Xcode 27 refuses to build. Remove the pod, add the package to your target and
take `FaceCover.swift`, `FaceExpression.swift` and `BodyObjects.swift` from
`native-samples/`. Needs Xcode 27 or later. Page: "Take it now" on a type
that is already full now opens the camera (it closed at once since 1.3.45);
see `CHANGELOG.md`.

### 1.3.46 — 10 December 2026

**Controller:** no update needed. Two analytics events for the 1.3.45
screens: `type_guide_tips_opened` when the (i) on a full-access guide screen
opens the tips card, and `topup_not_picked` when a camera shot for a type
already full is left in the grid unpicked. `native-samples/` is level with
the reference app again (`GroupCrop.swift` and the group-crop code since
1.3.33 were missing); a host on the reference app's files has nothing to do.

### 1.3.45 — 10 December 2026

**Controller:** update required: take `GalleryPhotos.swift` and
`GalleryScan.swift` from `native-samples/`. The host keeps its per-photo
analyses, crop boxes included, across a "Load more" pass; it used to empty them
at every scan start, so tiles fetched again during the pass came back uncropped.

**Flow**

- With full photo access, a type the search left empty shows a guide screen of
  its own, one each for the selfie, the front and the side, with the per-type
  bar: the progress pill, the plus menu ("Load more", "Take it now") and Next.
  The heading says none were found; its (i) opens a tips card with the type's
  example photos and tips (`photoTypeGuidePage` keys, see the text guide).
  Limited access keeps the guide with its camera button
  (`FULL_ACCESS_TYPE_GUIDE`).
- "Take it now" is on offer on a full per-type screen too; the shot lands in
  the grid unpicked, and a tap on it swaps it in (`TAKE_WHEN_FULL`).
- With full access, a "Load more" pass that brings no photo of the type on
  screen says so ("We couldn't find any recent side-view images of you.
  Please take them live."; keys `pickerPage.searchMoreNone<Type>Text`,
  `LOAD_MORE_NONE_NOTICE`).

### 1.3.44 — 10 December 2026

**Controller:** update required: take `BodyScore.swift` and
`GallerySettings.swift` from `native-samples/`. A tier candidate the flat
joints read as standing gets a second look from Vision's 3D body pose, and a
thigh swung past 55° or a knee bent under 55° takes its tier away
(`sittingDepthEnabled`). A further pass may ask for a wider window than the
`monthsBack` prop (see that section); the controller already scans what it is
sent.

**Flow**

- A seated person shot from above, or sitting high with the legs hanging, is
  no longer pre-selected or shown: the controller reads the pose in depth.
- On a full per-type screen a tap on another photo swaps it in for the
  oldest hand pick of that type, and the new one is analysed as usual
  (`SWAP_ON_FULL`). The full-access button and the plus menu's add row read
  "Load more".
- The selfie guide's oval is wider and a little lower, so the face fills it at
  a normal selfie distance; the guide lines are fainter, a dark room no longer
  turns the screen near-opaque around the oval, and the caption pill sits lower.
  Still a full-screen camera with no button: the photo is taken on its own.
- The camera opened for a second selfie, or for a front or side, no longer
  shows a zoomed preview on iPhone: the page reads the first frame's shape and
  reopens the camera swapped when it comes wide; a selfie from a per-type
  screen opens square (`CAMERA_PORTRAIT_RETRY_ON_FRAME`, `TOPUP_SELFIE_SQUARE`).
- "Search more photos" keeps going once nothing is left in the window: each
  tap asks for six more months while a whole six fits under 36; at 36, or
  from 33 and up, the button hides (`SEARCH_MORE_WIDENS`).

### 1.3.43

**Controller:** no update needed. The matching selfie arrives as a 9:16 frame
instead of a square one.

**Flow**

- Screens to the design: a full-screen selfie camera that takes the photo on
  its own once the face holds (a shutter only when the guide cannot start),
  the gender and height screens with their heading in the middle, a taller
  ruler and a pill unit toggle, gradient progress rings, empty circles on
  pickable photos, "Build" on the last screen. The powered-by, slide hint and
  footer, height subheading and guide footer lines are empty by default;
  buttons default to 16 px semi-bold (`style.button.buttonFontWeight`).
- The selfie camera streams 9:16 for the full-screen preview, so the face sits
  in the guide at the old distance (`SELFIE_STREAM_TALL`); the automatic shot
  waits for its two silent frames, so three frames reach the host every time.
- The per-type screens keep their heading and line whatever is ticked
  (`STEP_SHORT_HEADING` off).
- The selfie's caption pill says "Preparing face guide…" while the guide
  loads, and the guide-unavailable line when the shutter is shown instead
  (`SELFIE_CAPTION_STATES`).

### 1.3.42 — 9 December 2026

**Controller:** no update needed.

**Flow**

- Two text groups renamed, the old names still read: the "Take it now"
  camera's is `topUpCameraPage` (was `topUpPage`), the guide's is
  `photoTypeGuidePage` (was `typeGuidePage`), as is the root image block
  `config.photoTypeGuidePage`. The camera's opening heading and button can be
  set per type (`selfieHeadingTitle`, `frontButtonText`, …); unset, the shared
  ones show. `countingButtonText` moved into it from `capturePage`.
- The text doc lists which groups and names are accepted but not shown in the
  current build.

### 1.3.41 — 8 December 2026

**Controller:** no update needed.

**Flow**

- The selfie, front and side screens are reworded around the picks already
  made: "The clearest selfie is chosen." / "Swap it if another shows your face
  better."; "Your best full body photos." / "Swap any for one in fitted
  clothes that shows your whole body."; "Check these are you." / "Swap any
  for one that shows your whole body from the side."
  (`pickerPage.selfieStepHeadingTitle` and friends).

### 1.3.40 — 8 December 2026

**Controller:** no update needed.

**Flow**

- The five intro slides are reworded (`libraryIntroPage.slide1Text` …
  `slide5Text`; Android says "phone" for "iPhone").

### 1.3.39 — 8 December 2026

**Controller:** no update needed.

**Flow**

- The bar's plus opens a card above the bar with one row per way to add a
  photo, each a direct action: "Choose from camera roll" (Search more or Load
  more, when there is something to fetch) and "Take it now" (while the type is
  short). The plus reads as an X while the card is open and closes it; so does
  a tap outside. In 1.3.38 the rows and the X did not act.
- Bar sizes match the design: pill and Next share the width, 48 px tall, a
  30 px ring in the pill, a 48 px plus.

### 1.3.38 — 8 December 2026

**Controller:** update required for "Search more photos" to be worth a tap.
Without it a further pass downloads the matches it already has again. The new
controller replays the last scan's matches for the email without a download
when the store's face vectors still match the selfie (`cloudReplayMatches`),
reads front, side or unsure on the 320 px small copy and fetches full copies by
need, sides first while sides are short and clear fronts last or not at all
once ten are in (`cloudTypeFromPreview`, `cloudFrontEnough`, `cloudSideEnough`,
`cloudFrontSkipWhenEnough`).

**Flow**

- "Search more photos" on a type's guide screen, with full access, after a
  scan that left iCloud photos unreached. A further pass with the same selfie;
  the button hides once nothing is left (`SEARCH_MORE_ENABLED`).
- The per-type screens get a bottom bar: a grey pill with a small ring and
  the percent (the scan, then the step progress), a plus that opens a bottom
  sheet with "Take a photo" (while the type is short) and "Add photos" (Search
  more or Load more, when there is something to fetch), and Next or Continue. The ring leaves the heading there
  (`BOTTOM_BAR_V2`).

### 1.3.37 — 8 December 2026

**Controller:** no update needed.

**Flow**

- The swipe slider no longer gives past its first or last slide.

### 1.3.36 — 8 December 2026

**Controller:** update recommended. The iCloud pass now ends at its 90 second
limit whatever is still queued or downloading; past it no bigger copy is fetched
for a small face (`cloudHardStop`). One scan on mobile data had run ten minutes
on those fetches.

**Flow**

- The progress ring shows no number inside (`RING_SHOW_PERCENT` off).

### 1.3.35 — 8 December 2026

**Controller:** no update needed.

**Flow**

- The scan fills the ring to 95%; the last 5% is the host's end-of-scan checks,
  done at scan complete (`RING_SCAN_CAP`).

### 1.3.34 — 8 December 2026

**Controller:** update recommended for libraries mostly in iCloud. The per-scan
download cap is now spent on the best thumbnails first, not the newest
(`cloudStrongFirst`): selfies and a lone person at least 0.6 of the frame tall
start at once, shorter lone people wait for the local pass to end and go tallest
first in the room left. The mobile data cap is 200, as on Wi-Fi. After three
small-copy downloads in a row time out or fail, no more start, the queued ones
are dropped and the scan ends at once, so the user goes on with what was found
(`cloudSlowLinkEnabled`). Nothing about the link is remembered
between scans; photos the cap or the link left are tried again next time, and
photos a download judged are decided from the scan store without one.

**Flow**

- The ring right of the heading is the one place for progress: the scan while
  it runs, then the per-type screens. The footer's bar and lines are not shown
  while the scan runs (`RING_SCAN_PROGRESS`).
- The build screen shows the ring too: 0 to 95% over 2 minutes on a clock, then
  100% when the Muse arrives (`BUILD_RING`).

### 1.3.33 — 7 December 2026

**Controller:** update required for group photos. The edge crop of 1.3.32 cut
into the shopper when a friend stood against them, and went up as a strip near
1:5 tall, which the build service refused. The cut now never comes inside the box
around the shopper's face and joints plus the tight box's side margin, the crop
keeps the tight box's rows instead of the full height
(`uploadCropEdgeFullHeight` off), and every box that is shown or sent is checked
to hold the face and every read joint, else the tight box or the whole photo goes
(trace `uploadCropRefused`).

**Flow**

- Fronts and sides the controller marks unusable (sitting, lying down, gated,
  torso unread) are no longer shown on the per-type screens
  (`HIDE_UNUSABLE_TILES`).
- The camera for a second selfie, a front or a side no longer shows a zoomed
  preview on iPhone: a wide first frame makes the page reopen the camera once
  with the sides swapped, and a selfie asked for from a per-type screen or a
  guide opens square like the matching selfie. Switches
  `CAMERA_PORTRAIT_RETRY_ON_FRAME`, `TOPUP_SELFIE_SQUARE`.

### 1.3.32 — 7 December 2026

**Controller:** update recommended. The host now tells the page what the user
granted for the photo library (full, limited or denied, and whether the prompt
was shown this time), before any scan work; the page records it as the
`photo_access` event and the scan report carries it as `access`.
A true profile with a hand behind the back, or an arm held out, is no
longer filtered as a loose garment: the arm is left out of the torso's depth read.
"Load more photos" under limited access ended the app: the picker call lives in
the `PhotosUI` framework, which the project did not link, so the call reached a
method that did not exist at run time. The project now links `PhotosUI`. The host
also refuses to present the picker while another sheet or alert is up and
reports that instead, and the app suppresses iOS's own "Select More Photos"
alert (`PHPhotoLibraryPreventAutomaticLimitedAccessAlert`). Events
`pick_more_opened`, `pick_more_blocked`; scan summary `pickMoreOpened`,
`pickMoreBlocked`.
A shopper at the edge of a group photo is shown and sent as the photo cut at the
side the others stand, full height with the view kept, instead of the tight box;
in the middle of a group the tight box stays (`uploadCropEdge`). iCloud-only
photos are downloaded when the person on the thumbnail is 0.4 of the frame tall,
not 0.6, which doubles the full-length photos that pass; the scan report says why
a thumbnail was refused, and the earlier skips are judged again on the next scan.
The match carries `cropped: true` for a photo shown and sent as its crop.

**Flow**

- Photos fill their tiles edge to edge; a cropped group photo is shown whole over
  a blurred copy of itself (`BLUR_TILE_FILL`). Display only.
- The selfie screen waits for the scan: its tiles and Next are held until the
  scan ends, so the front and side screens are never seen mid-scan, and Continue
  no longer stops a running scan. The pre-selected front and side picks can be
  unticked and swapped like the selfie. A "Load more photos" pass locks the
  screen like the first scan, with the progress bar and count. Switches
  `SELFIE_STEP_WAITS_FOR_SCAN`, `CONTINUE_STOPS_SCAN` (off),
  `LOCK_PRESELECTED_BODY` (off) and `LOAD_MORE_LOCKS_PICKER`.

### 1.3.30 — 4 December 2026

**Controller:** update recommended. A library photo with other people in it
that the scan scored from the shopper's crop is shown as that crop on every
screen and uploaded as it, so the build sees the shopper alone; every other
photo is shown and sent whole, as before. Older controllers keep working with
this page.

**Flow**

- The per-type picker tiles match the design: 4:5 with small rounded corners,
  four to a screen, each photo shown whole and fading in as it loads; a ticked
  tile is outlined and carries a smaller tick. The front and side guide buttons
  read *Next* like the selfie guide. The "how the search works" loop before
  photo access runs faster. The page accepts `cropped: true` on
  `onGalleryFullImage`.

### 1.3.29 — 3 December 2026

**Controller:** update recommended. The library scan gives the same second look to a
photo it found no face in, so a true profile in the library is no longer skipped
as "no face", and a side turned 45–70° whose torso the near arm covers is
usable (Tier B) instead of getting no tier. A side the selfie cannot place is
held against the shopper's other matched photos too, so a side turned well
away from the camera matches when a front or three-quarter of the same person
is in the scan.

**Flow**

- The picker is now three screens, one per photo type: selfies (1 of 3), fronts
  (2 of 3), sides (3 of 3), each showing only its type while the scan fills it,
  with the progress bar in the footer. Next on the selfie screen enables at one
  tick; the body screens need two; Continue on the side screen starts the
  build, stopping a scan still running. A type the scan never found shows a
  guide (good and bad example, one line) whose button opens the camera for that
  type, in place of the five-shot camera fallback. Each screen has one button
  that switches between Next (or Continue) and *Take it now — <type>*. The
  grid is two columns of rounded tiles; a ticked tile shows a tick only.
  Switch `PICKER_PER_TYPE`;
  text keys `pickerPage.stepLabel`, `nextButtonText`, `continueButtonText`,
  `selfieStep*`, `frontStep*`, `sideStep*` and the new `typeGuidePage`; events
  `picker_step_shown`, `picker_step_next`, `picker_step_back`,
  `type_guide_shown`, `type_guide_camera_opened`, `scan_stopped_by_continue`;
  `previewPhase` values `pickerSelfie`, `pickerFront`, `pickerSide`,
  `guideSelfie`, `guideFront`, `guideSide`.

### 1.3.26 — 2 December 2026

**Controller:** update recommended. A side photo whose
face reads just over the match line is kept when a sure match from the same
two minutes, in the same clothes, is in the scan (session rescue), and a
profile in fitted trousers is no longer dropped as a loose garment (the legs
check is skipped side-on). A side taken with the flow's camera is accepted as
the shopper up to a face distance of 0.80, since the selfie is minutes old and
from the same hands, and a camera shot with no face found gets a second look at
the head before it is refused. Older controllers keep working with this page.

**Flow**

- A camera shot the host or the page refuses no longer counts toward the
  twelve-shot limit, and the host drops its bytes at once; only accepted shots
  are stored and counted.

### 1.3.21 — 1 December 2026

**Controller:** update recommended. Two new reads on the full-length photos:
a true 90° profile scores its torso from the body's depth instead of reading
nothing, so it can be Tier A and picked; and a side photo cut at the knee
passes as a knee-length side, sent with `kneeUp: true`. Fronts still need the
ankle. Older controllers keep working with this page.

**Flow**

- A side slot takes a true side before a three-quarter whenever one is
  available; the different-session rule applies among the true sides. Switch
  `PRESELECT_TRUE_SIDE_FIRST`.
- A knee-length side is picked only when no head-to-toe side is left for the
  slot, and ranks after every head-to-toe photo.

### 1.3.20 — 25 November 2026

**Controller:** update optional. The scan report's User-Agent token names the
platform and build (`photoApp/ios/<build>`), for the telemetry page's filters.

**Flow**

- The top-up camera on Android no longer looks zoomed: a landscape stream is
  asked for again with the sides swapped. Switch `CAMERA_PORTRAIT_RETRY`.

### 1.3.18 — 5 November 2026

**Controller:** update recommended. It sends the app's Home Screen name as
`config.appName`, and selfies looking down are ruled out from 5°. Older
controllers keep working with this page.

**Flow**

- Refusing photo access, or a camera that will not open, now shows a
  step-by-step guide: "Search for {appName} in Settings", then the Photos or
  Camera step, with a drawn copy of the iOS Settings page and one *Open
  Settings* button. The camera guide replaces the camera screen on the
  selfie, photo and top-up steps; a busy camera offers *Try again* instead.

**Setup**

- `config.appName` is used: send the app's name. New text keys in
  `libraryBlockedPage` (`step1Text`…`step3Text`, `footerText`) and
  `cameraBlockedPage` (`headingTitle`, `step1Text`, `step2Text`,
  `busyHeadingTitle`, `busyStepText`, `unknownHeadingTitle`); see
  GALLERY_PICK_TEXT_CONFIG.md. Switch `PERMISSION_GUIDES`.

### 1.3.17 — 5 November 2026

**Controller:** update recommended. The screen stays on from upload start to
build end, and the new `GALLERY_TOKEN_EXPIRED` message is answered with a fresh
`RENDER_COMPONENT`. Older controllers keep working with this page.

**Flow**

- A build wait survives the phone going to sleep or the app to the background:
  on return the profile is checked and the socket reopened, for up to 20
  minutes from when the server accepted the build. A dropped socket no longer
  fails the build.
- A build accepted before the page reloaded (inside the running app) is picked
  up again on "Creating your Muse", with its photos. Closing the app forgets it.
- A session token refused mid-build is renewed once through the host.

**Setup**

- `onComplete` gains `resumed`; `onRetry` gains `resumed`. New message
  `GALLERY_TOKEN_EXPIRED` from the page. New text keys
  `failedPage.resumedSubHeadingTitle` and `resumedButtonText`. See
  CHANGELOG.md for the events and switches.

### 1.3.16 — 4 November 2026

**Controller:** update recommended for the two new socket callbacks. Older
controllers keep working.

**Flow**

- After a 10-minute socket timeout the page asks `/user/profile`; when it says
  this build's Muse was made, the Muse loads instead of the timeout error.
- The building screen's strip no longer flashes on iPhone.

**Setup**

- New callbacks `onMuseSocketOpen` and `onMuseSocketClose` (with the close
  `code`, `reason`, `wasClean`, `early`). See the table above.
- Bridge callback events are named `<shopDomain>/bridge/<callbackName>`.

### 1.3.15 — 4 November 2026

**Controller:** no update needed. Page change only.

**Flow**

- With the phone's Reduce Motion on, the building screen shows one chosen
  photo at a time, fading to the next, instead of a strip that stood still.
  Behind `BUILDING_FADE_WHEN_REDUCED_MOTION`.

### 1.3.14 — 3 November 2026

**Controller:** update recommended for sandbox builds that post scan reports.
Older controllers keep working.

**Setup**

- `onGalleryScanReportStored { id, photos }`: sent once Swan's scan ingest has
  stored the scan report (builds whose `SwanEnvironment` posts one). The page records it as the
  PostHog event `<shopDomain>/gallery/scan_report_stored` with the user's
  email and run id. See the table above.

### 1.3.13 — 3 November 2026

**Controller:** no update needed. Page change only.

**Flow**

- With no Tier A selfie, the best Tier B selfie (score 0.60 or more, eyes at
  least 90 px apart) is pre-selected instead of leaving the slot empty. It can
  still be swapped. Behind `PRESELECT_SELFIE_B_FLOOR`.

### 1.3.12 — 3 November 2026

**Controller:** no update needed. Page change only.

**Flow**

- The picker grid shows every selfie, but a front or side only while it is
  selected (the scan's picks and camera shots). Until the scan ends it holds
  selfies only; a front or side the scan could not find is taken with the
  camera. Behind `SHOW_ONLY_SELFIES_AND_PICKS`.

### 1.3.11 — 3 November 2026

**Controller:** no update needed. Page changes only.

**Flow**

- In the picker, only a type the selection is still short of can be picked.
  Put a selfie down and only selfies stay tappable; the same for front and
  side. A photo whose type an older controller sends only after the tap is
  put back down, with a short message, when its type is already full.
- The grid tiles no longer show the score, the photo id or the ⓘ score
  sheet. The switches in `galleryConstants.ts` (`SHOW_SCORE_BADGE`,
  `SHOW_ID_BADGE`, `SHOW_SCORE_DETAILS`) bring them back for review.

### 1.3.10 — 2 November 2026

**Controller:** update recommended. The update replaces
`ViewController.swift`, `FaceExpression.swift` and `FaceCover.swift`. Older
controllers keep working with this page.

**Flow**

- Selfies are measured against where the shopper's eyes usually rest, taken
  from their own selfies when the scan ends. Selfies whose score changes are
  sent again, and the page now uses the new values.
- Selfies looking off the camera, shot from far below or above, too dark, or
  blurred against the shopper's other close selfies are ruled out.

**Setup**

- `summary` gains `blurBaseline`. See CHANGELOG.md for the full list.

### 1.3.9 — 2 November 2026

**Controller:** update recommended. Older controllers keep working with the
1.3.8 ranking; the score sheet then shows the parts and readings only. The
update replaces `ViewController.swift`, `FaceExpression.swift` and
`ScanStore.swift`. The first scan after the update is a full one.

**Flow**

- A selfie's head tilt is read by the MediaPipe face model, which tells a
  camera above the face from one below. Level selfies that the old reading
  marked as tilted now rank where they should.
- A camera below the face costs the selfie a little for each degree, down to
  a floor, so a small change in the reading moves the score a little.
- A frown caps expression at 0.6, the other expression caps stay at 0.5.
- Each scored tile shows an ⓘ in its corner for review. A tap opens a sheet
  with how the score was worked out: each part and its weight, every point
  behind it with its working, the score and grid-order calculations, and
  the raw readings.

**Setup**

- `onGalleryMatchFound` gains `scoreReasons`, `scoreSignals` and
  `orderParts`. `scoreInputs` gains `mpPitch`, `mpYaw`, `mpRoll`,
  `faceRatio`, `gazeUp`, `gazeDown`, `gazeSide`, `eyeYaw` and `eyePitch`.
  See the table above.
- The sheet is behind `SHOW_SCORE_DETAILS` in `galleryConstants.ts`.

### 1.3.8 — 30 October 2026

**Controller:** update required for the new ranking. Older controllers keep
working and get the 1.3.7 ranking; an older page ignores the new fields. The
update replaces `ViewController.swift`, `FaceExpression.swift` and
`ScanStore.swift`, and adds `BodyScore.swift`, `BodyObjects.swift` and a
4.6 MB model file (`FaceModels/efficientdet_lite0.tflite`) to the app target.
The first scan after the update is a full one.

**Flow**

- Selfies get the v2 score: head pose and camera distance, light, gaze,
  expression, how much of the face shows, and detail. Tier A at 0.70 and
  over. Only a Tier A selfie is pre-selected; a wide-eyed one only when no
  other is left.
- Front and side photos are scored on the body, not the face: how well the
  clothes show the torso, legs and arms, the pose and the sharpness. A suit,
  sherwani, gown or sari, a loose top, or a bag or umbrella over the body
  ranks lower; objects over a quarter of the body make the photo unusable.
  Sunglasses, a smile or closed eyes no longer rule out a full-length photo.
  Tier A at 0.60, usable from 0.45. Head to toe means the head, at least one knee and
  at least one ankle in frame; the ankle counts at a lower confidence than other joints.
- The grid is ordered Tier A first, newer photos and the shopper's
  favourites ahead within it. When the scan ends: the picks, then the other
  selfies, then the fronts and sides.
- The second front and side come from another session, at least an hour
  away, or from the same session in a clearly different outfit.
- Pre-selected fronts and sides stay selected; a tap shows a short message.
  The selfie can be swapped. The subtitle says what was found and what is
  still needed.
- A photographed ID card, passport or page with the shopper's face is left
  out.
- A borderline match that looks like the shopper's other photos is kept.

**Setup**

- `onGalleryMatchFound` gains `tier`, `usable`, `outfit`, `wideEyes`,
  `order` and `takenAt`; `scoreParts`, `scoreInputs` and `scoreFilter` carry
  the v2 values. See the table above.
- New text keys: `pickedSubHeadingTitle`, `pickedPartialSubHeadingTitle`
  and `lockedPickNotice` (GALLERY_PICK_TEXT_CONFIG.md).
- `summary` gains `documentRead`, `documentLabelled`, `handwritten`,
  `faceOnPage`, `faceOnDocument`, `textHeavy` and `ownKept`.

### 1.3.7 — 29 October 2026

**Controller:** update recommended. Older controllers keep working; without
the update there are no three-quarter photos, no selfie gates and no cover
gates. A controller with the new sort needs this page or later. The update
adds `FaceCover.swift` and a 16.4 MB model file to the app target.

**Flow**

- Photos are sorted the v2 way. A selfie is a face with no knee or ankle in
  frame and eye spacing of 60 px or more in the original; a knee-up photo is
  never a selfie. A full-length photo turned 30° to 45° is a three-quarter
  and fills a side slot; from 45° it is a side.
- Head-to-knee photos are not shown: only head to toe counts as full length
  (the controller's `kneeLengthEnabled`, off). The page still pre-selects a
  `kneeUp` photo last when a controller sends one.
- Selfies meet the v2 gates. A selfie with the head pitched over 15° or
  turned over 20°, the mouth open, teeth showing without a smile, a black or
  blown exposure, the face at the frame's edge, the camera under 25 cm, or
  no camera data in the original is left out, where it used to rank low or
  pass. A smile showing teeth still ranks low. A selfie whose eyes are far
  more closed than the shopper's usual is withdrawn at the end of the scan
  through `dropped`.
- Covered faces are left out. A selfie with a cap or hat (which used to rank
  low), a hood or band over the hairline, a scarf, mask or collar over the
  jaw, or anything but skin and hair over the face is left out. Eyeglasses
  are fine.

**Setup**

- `onGalleryMatchFound` and `onGalleryPhotoAnalysis` gain `kneeUp`; `type`
  gains the value `three-quarter`. `summary` gains `matchedThreeQuarter` and
  `selfieSmallEyes`.
- `scoreInputs` gains `cameraCm`, `irisPx`, `eyeSpacingPx`, `focal35`,
  `focalAssumed` and `cameraData`, and `coverHairline`, `coverJaw` and
  `coverFace` when the segmenter read the photo; `scoreFilter` gains the new
  gate names. `summary` gains `unusableGates`, `eyeDropped`, `eyeBaseline`,
  `coverHints`, `focalAssumed`, `coverRead` and `coverFacts`.

### 1.3.6 — 28 October 2026

**Controller:** no update needed. Page fixes only.

**Flow**

- Pre-selection still takes one photo per shot, but when every photo of a new
  shot for a slot scores under 0.5, the best photo left fills it even if it
  repeats a shot already picked (`PRESELECT_REPEAT_BELOW`).
- Fixed: the matches the controller holds back until the end of the scan are
  now ranked with the rest and considered for the picks. They used to sit at
  the bottom of the grid unsorted and were never pre-selected.

### 1.3.5 — 28 October 2026

**Controller:** update recommended. Older controllers keep working; without
the update, a second scan takes as long as the first, iCloud downloads on
mobile data keep the 20 s limit, and the score breakdown is not sent. The
full list is in `CHANGELOG.md`.

**Flow**

- Each grid tile shows the host's score (0–1) in its corner, the number the
  grid order and the pre-selection follow, so the ranking can be reviewed on
  the phone. Behind `SHOW_SCORE_BADGE` in `galleryConstants.ts`, on in this
  release.
- The controller keeps what it learned about each photo between scans, on the
  phone only (new file `ScanStore.swift`): a second scan for the same account
  counts the known photos without loading them, compares the new selfie with
  the stored face vectors, and loads only a possible match. Same results, a
  fraction of the time, and an iCloud photo is downloaded once in its life.
  The file is private to the app, excluded from backups and deleted when
  another account signs in. Details in `GALLERY_PICK_IOS_CONTROLLER.md`.
- Each iCloud download is given 30 s on mobile data; 20 s on Wi-Fi as before.

**Setup**

- `summary` gains `storeDecided` (photos counted from an earlier scan without
  loading), `storeCloudSkipped` (iCloud photos skipped on an earlier verdict),
  `storeWritten` and `storeRecords` (records written this scan, and held);
  absent when the store is off.
- `onGalleryMatchFound` gains `scoreParts`, `scorePenalties` and
  `scoreFilter`, the breakdown behind `score` (see the message table).
- The score details of the photos a user selects are sent to Swan's
  analytics. No photo ids, no images.

### 1.3.4 — 27 October 2026

**Controller:** update recommended. Older controllers keep working; without
the update, iCloud photos with a small face are matched on too small a copy,
the flat-face ranking does not apply, and the new fields are not sent. The
full list is in `CHANGELOG.md`.

**Flow**

- Library selfies with the head pitched more than 15° or turned more than 20°
  rank below every level selfie; never hidden. Fronts and sides unchanged.
- The camera selfie is sent back (`selfie-not-frontal`) from 15° of tilt,
  was 25°.
- iCloud photos are fetched at the scan's own size, a bigger copy only when
  the face would be too small; three downloads at a time on mobile data, six
  on Wi-Fi, each given 20 s. A matched iCloud photo whose original is too
  slow to size is shown when its pixel count rules out the 10MB cap.

**Setup**

- `summary` gains
  `cloudFirstDownloadedDate`, `cloudLastDownloadedDate` (capture dates,
  `yyyy-MM-dd`), `cloudFirstDownloadedAtMs`, `cloudLastDownloadedAtMs` (ms from
  the start of the scan), and `matchedFirstDate`, `matchedLastDate` (newest and
  oldest match).
- `summary` gains `tilted`, `sizedByPixels`, `cloudParallel`, and
  `cloudFailures` (iCloud download failures by reason: `diskFull`,
  `timedOut`, `other`; absent when none failed).

### 1.3.3 — 23 October 2026

**Controller:** update recommended. The 1.3.2 `ViewController.swift` still
works; without the update, photos saved from other apps or taken with Live
Photos off are not scanned, and the wider iCloud pass does not apply. The full
list is in `CHANGELOG.md`.

**Flow**

- Every photo in the window is scanned except real screenshots. The 1.3.2
  controller dropped every photo without a Live, HDR or depth flag.
- iCloud: up to 200 photos on Wi-Fi, 100 on mobile data, Low Data Mode
  included; the wait after the local pass runs to 90 seconds while confirmed
  photos are still coming down; each download gets 20 seconds.
- No match: the camera takes five photos (a selfie, two front, two side), the
  same set as the picker, instead of three. The text depends on photo access.

**Setup**

- `summary` gains `cloudWaitMs`. New text keys `capturePage.limitedHeadingTitle`
  and `capturePage.limitedSubHeadingTitle`.

### 1.3.2 — 22 October 2026

**Controller:** update recommended. The 1.3.0 and 1.3.1 `ViewController.swift`
still work; without the update, photos that are only in iCloud are not searched
and the sign-in screen does not wait for the page. The full list is in
`CHANGELOG.md`.

**Flow**

- Photos that are only in iCloud are searched: a small copy confirms one person,
  then the photo is fetched and matched like a local one, within a cap and a
  30 second wait after the local pass.
- The selfie guide runs on the CPU (wasm): no first-run shader compile.

**Setup**

- `onGalleryScanComplete` `skipped` gains `cloudFullLength`; `summary` gains
  `cloudPreviewOut`, `cloudLargerDownloads`, `cloudOnMobile`, `frameQualities`,
  `blendSpread`, `blendShift`, `memoryPeakMB`.

### 1.3.1 — 22 October 2026

**Controller:** no update needed.

**Flow**

- The three photos taken in the flow, and "Take it now", get a front/rear camera
  switch. Muse builds wait up to 10 minutes.

**Setup**

- New text keys: `searchingPage.progressPreText`, `progressPostText`,
  `pickerPage.scanningStatusPostText` — see `GALLERY_PICK_TEXT_CONFIG.md`.

### 1.3.0 — 22 October 2026

**Controller:** update recommended. The 1.2.0 `ViewController.swift` still works;
without the update the selfie checks, the face matching and the ranking below do
not run. The full list, and the files to add, are in `CHANGELOG.md`.

**Flow**

- The selfie screen guides the shot: an oval over the preview with one hint at a
  time, green when the face fits, and the button enables only then. In a dark
  room the screen flashes white as the photo is taken. If the guide cannot
  start, the plain camera is shown and the button enables anyway.
- After the shot, the controller sends the selfie back for a retake when it is
  not one face looking at the camera, or too blurred to match from, with the
  reason shown on the selfie screen.
- Photos are matched on the face with a model on the phone, scored for the
  Muse, and the best of each type is pre-selected when the scan ends. Repeated
  shots are pre-selected once. Photos with sunglasses, a hand over the face or
  closed eyes are left out; caps, smiles, wide eyes and open mouths rank lower.
- Results keep the order they were found in, newest first; nothing moves when
  the scan finishes.
- Three selfie frames reach the controller — two taken silently while the face
  fitted the oval, plus the tapped one — and it matches against the sharpest.
  New `GALLERY_SCAN_START` field `referenceImages`.

**Setup**

- New `selfiePage` text keys for the guide hints and the retake reasons — see
  `GALLERY_PICK_TEXT_CONFIG.md`.
- New `onGalleryScanComplete` errors: `several-faces-in-selfie`,
  `selfie-not-frontal`, `selfie-too-blurry`.
- `onGalleryMatchFound` gains `distance`, `score` and `dupGroup`;
  `onGalleryScanComplete` gains `dropped` and `summary`.

### 1.2.0 — 7 October 2026

**Controller:** no update needed. The 1.1.0 `ViewController.swift` works as it
is; to pin this release, point `sdkURL` at `/v1.2.0/index.html`.

**Flow**

- Gallery Pick opens on the "Create your Muse" screen, with Start leading into
  the flow.

### 1.1.0 — 7 October 2026

**Controller:** update to the 1.1.0 `ViewController.swift` to send original
photos and Live Photos. The 1.0.0 controller also works with this release.

**Photos**

- **Original files.** Photos are uploaded as the original files from the
  library, not re-encoded copies. A photo whose original is over 10MB is not
  shown in the results.
- **Live Photos.** The motion is sent alongside the photo. Until our servers
  accept the video format, the photo uploads on its own and the Muse builds as
  normal.
- **One photo at a time.** Each photo uploads on its own, and `onUploadEnd`
  fires after every file, including failures.

**Matching (controller)**

- Photos with anyone else in them are left out. People far in the background
  don't count.
- A selfie is judged the same way whether the phone was held upright or
  sideways.
- Full-length photos must show the whole body, head to toe.
- Front and side photos are told apart by body position, so a side-on body with
  the face turned to the camera counts as a side photo.
- A front or side photo in loose clothing that hides the body (a gown, sari,
  kimono, cloak, poncho or jacket, or a torso or legs far wider than the
  joints) is left out, like a covered face. A suit stays, ranked lower.
- Photos stored only in iCloud are searched when their thumbnail looks like a
  selfie: a small copy is downloaded over Wi-Fi, at most 40 per scan, and put
  through the same checks. Full-length photos only in iCloud are not searched.
  Not in Low Data Mode.
- **Requires iOS 17 or later.**

**Setup**

- **`token` and `userDetails` are required.** `userDetails` must include `email`
  and `shopDomain`. Without them nothing uploads, and Build reports an `onError`
  with stage `config`.

### 1.0.0

The release live before versioning began.

---

## Support

| | |
|---|---|
| Reference host | `native-samples/ios/ViewController.swift` — a complete, working implementation of every message in this document |
| Full list of text keys | `GALLERY_PICK_TEXT_CONFIG.md` |

The reference host is the answer to most questions here. If a payload shape in
this document is ambiguous, that file is what the component was tested against.
