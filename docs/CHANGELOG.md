# Changelog

All notable changes to the Swan web components, newest first: the npm package
`@swan-admin/swan-web-component` and the mobile bundle that iOS apps load.

**npm:** `npm install @swan-admin/swan-web-component@<version>`.

**Mobile:** every release has its own fixed address, for example
`https://swan-mobile-web-component.swan.so/v1.2.0/index.html`, and
`https://swan-mobile-web-component.swan.so` always serves the latest. To stay on
a release, set `sdkURL` in `ViewController.swift` to its address. The page
reports its version in the `WEB_READY` message, a version that was never
published loads the latest instead, and each entry says whether
`ViewController.swift` needs updating.

**For iOS apps:** the app loads the mobile page only, so the mobile entries are
the ones to follow. The page is built from the same source as the npm package,
and every npm fix and option listed further down is already in it from 1.1.0
onwards; those entries are kept for reference and need nothing on your side.

---

## [1.3.48] — 2026-12-17

- **Controller: 54 settled switches baked in.** The gates, reads and scores that
  have been on for weeks in the iOS reference host are no longer behind
  constants in `GallerySettings.swift` and the other controller files: the gap
  rule, single-face and head-to-toe checks, the group crop, the upload crop
  itself, the selfie gates and score, the body score, garment and document
  reads, the capture checks, the second look at the head, and the rest. The
  span and foot-room body checks, which the head-to-ankle rule had replaced,
  and the Low Data Mode skip, which was off, are removed with their constants;
  the scan report's `lowData` count (always 0) goes with them. Kept: the two
  that are off (`uploadCropEdgeFullHeight`, `noCameraDataGateEnabled`), the
  debug ones (`ScanStore.enabled`, `uploadCropShown`), the client-facing crop
  choices (`uploadCropGroupOnly`, `uploadCropTight`, `uploadCropEdge`) and the
  December rules still being tuned (the `cloud*` switches, the session and
  matched-face rescues, the side torso, profile and sitting reads, knee-length
  sides). No behaviour change; the scan rules version stays 15.
- **"Search more photos" fetches the fronts the first pass left.** Once ten
  fronts are in, the scan leaves further clear fronts in iCloud unfetched
  (`cloudFrontSkipWhenEnough`) but still counts them as left, so the button
  stayed and every tap ran a pass that skipped the same photos again. A
  further pass for the same selfie now fetches them
  (`cloudFrontFetchOnFurtherPass`); the report says which pass it was
  (`furtherPass`). iOS controller change in `ViewController.swift`,
  `GalleryScan.swift`, `GalleryPhotos.swift` and `LibraryScan.swift`; no page
  change.

- **Page: `onCaptureComplete` removed, and the picker is per-type only.** The
  callback fired only from the five-shot fallback, which is gone, so the prop,
  its `GalleryCaptureResult` type and the host callback name are removed; a
  host still passing it gets a TypeScript error and nothing else. The picker's
  `step` props are required and its one-grid branches (coverage row, "pick at
  least N" heading, pick-order badges, fronts-and-sides-only filter) are gone.

- **Page: 33 settled switches baked in.** Behaviour that had been on (or off)
  for weeks with nobody flipping it is now the only behaviour, and the other
  path is gone: the three per-type screens and their guides (the one-grid picker
  and the five-shot camera fallback are removed, with the `capture` phase and
  the `capture_*` and `scan_stopped_by_continue` events), the grid from the
  scan's start with skeleton tiles and the finishing line, the per-type bottom
  bar, the selfie's 9:16 stream and caption states, the camera's swapped
  re-ask from settings and from the first frame, the square second selfie, the
  per-type camera copy and the old `topUpPage` / `typeGuidePage` group names,
  the blurred tile fill, pre-selection rules (Tier A selfies only, wide eyes
  last, Tier B fallback, true side first, picks first and selfies first in the
  scan-end order), locked picks of any tier, counted top-ups of accepted shots
  only, "Search more" widening and its empty-type notice, the build's
  foreground re-check, retry on a dropped socket and token renewal on 401, the
  reduced-motion fade, and the short "one more … would help" heading (its three
  `*StepShortHeadingTitle` names are dropped from the text config). No
  behaviour changes. Controller update: no.

- **Page: the full-access guide holds still, and holds through "Search more".**
  Its two boxes are plain grey now, no loading sweep: the search has ended, and
  a sweep said "still looking" (`GUIDE_BOXES_STATIC`). "Search more" tapped on
  the guide keeps the guide on screen while the pass runs, plus and Next held,
  and the grid takes over only once a photo of the type arrives; before, the
  pass swapped in the grid with skeleton tiles (`GUIDE_STAYS_ON_SEARCH_MORE`).
  The "none of this type" notice shows on the guide at the end of the pass.
  Limited access unchanged. Controller update: no.

- **A face just under the floor on a reduced phone copy is read from iCloud.**
  With "Optimise iPhone Storage" on, Photos answers the scan render from the
  reduced copy it keeps and does not flag the photo as in iCloud; when the face
  then came in under 120 px, the scan looked for a bigger copy on the phone,
  found none, and did not go to iCloud for one since the render had not come
  from there. The photo was "face too small" and the scan store kept that
  answer. The same photo passed on a day the phone held a full copy. Such a
  photo is now fetched bigger from iCloud like an iCloud-loaded one, under the
  same caps and time limit (`cloudLargerForPhoneCopy`); its trail entry says
  `largerFrom`, and the summary counts them in `cloudLargerPhoneCopy` (within
  `cloudLargerDownloads`), which the page's `scan_complete` event also carries
  as a field of its own. The scan store's rules version is 15, so stored "too
  small" verdicts are judged again once. iOS controller change in
  `FaceVision.swift`, `ViewController.swift`, `LibraryScan.swift` and
  `ScanStore.swift`; page: the one event field.

- **Limited access scans every shared photo.** iOS hands the scan no thumbnail
  for an iCloud-only photo shared through the limited picker, and the thumbnail
  test read that as "nobody", so a hand-picked set of iCloud photos found
  nothing. Under limited access every iCloud-only photo the user shared is now
  downloaded and judged, past the thumbnail test, the small-copy test and an
  earlier scan's thumbnail verdict (`limitedDownloadsAll`).
- **Small faces on iCloud photos get the larger copy.** A photo with no face on
  the scan render goes to the head-crop retry, which cut the head from the
  largest copy on the phone only; for an iCloud-only photo that is the render
  itself, so a far face stayed under the 120 px floor and the larger copy was
  never fetched. The retry now fetches it from iCloud when the original clears
  the floor (`headCropLargerFromCloud`). And the larger copy is sized by the
  short side, so a portrait photo's face really clears the floor
  (`largerCopyBySide`); the trail notes `headCropFaceLarger`. Both apply under
  full and limited access and to every type.
- **At most 3,000 new photos per pass.** A very large library made one pass
  walk every photo in the window (9,800 for one tester, five minutes of
  thumbnail reads alone). The local pass now walks the newest 3,000 photos
  the scan store has not judged yet, plus every photo it has, and counts the
  rest as left (`scanPhotoCap`), so "Search more photos" shows and the next
  pass continues into them. `skipped` gains `photosLeft`; with
  `scanCapCountsAsCloudLeft` they are also inside `cloudLeft`, which is what
  the page reads for the button. iOS controller change; no page change.
- **Scan reports say where the time went.** `summary` gains `localPassMs`,
  `localJudgeMs`, `cloudJudgeMs` (the checks on photos in each pass),
  `cloudWaitOnlyMs` (time spent waiting on iCloud alone), `storeSaveMs`,
  `memoryAtStartMB`, `memoryAtCloudStartMB`, `memoryAtEndMB`,
  `physicalMemoryMB`, `thermalState`, `thermalPeak`, `lowPowerMode`,
  `activeProcessors`, `freeDiskMB`, `networkType` (wifi, cellular/5G, 4G, 3G
  or 2G, wired, other or offline, `+lowData` in Low Data Mode),
  `footprintAtEndMB` and `availableAtEndMB` (what iOS charges the app with and
  how much more it may take), `cloudParkedPeakMB` (the most downloaded photos
  held unread at once) and `memoryWarnings`. The report's `checks` gain
  `memoryTrace` (`[atMs, residentMB, footprintMB, availableMB, parkedMB]`
  samples) and `slowest` (the ten photos
  whose checks took longest), and each trail entry its `judgeMs`, `atMs`, `pass` and
  `footprintMB`. iOS controller change in `LibraryScan.swift`; no page change.

## [1.3.47] — 2026-12-15

### Mobile

- **Page: "Take it now" on a full type opens the camera.** Since 1.3.45 the
  plus menu's camera row stays on for a type that is already full, but a tap
  on it closed the sheet and redrew the grid without opening the camera: the
  return-by-itself rule (back to the grid once the type is full and no shot is
  being checked) fired the moment the camera opened, as the type was already
  full. The rule now waits for a shot of this visit, so a camera opened on a
  full type stays open until a shot lands or the user goes back; a short type
  still returns by itself once the shots fill it. Controller update: no.
- **MediaPipe comes from Google's Swift package (controller).** The
  `MediaPipeTasksVision` CocoaPod is deprecated by Google, and its targets
  declare iOS 12, which Xcode 27 refuses to build; Google's only current
  distribution is the Swift package at
  `https://github.com/google-ai-edge/mediapipe`. The sample project now depends
  on that package, pinned to the exact version 1.4.0 (`Package.resolved` is
  committed), product `MediaPipeTasksVision`; the Podfile, the Pods folder and
  the workspace are gone, so the project opens from `photoApp.xcodeproj`. The
  package needs Xcode 27 or later: its Swift interfaces are written by that
  compiler. The package is a Swift API, so three files changed where they
  build MediaPipe options and read results: `FaceCover.swift`
  (`outputCategoryMask`, the mask read through `uint8Elements`),
  `FaceExpression.swift` (and the head-pose matrix, which the package hands
  over transposed against the 0.10 pod; the read swaps row and column so
  pitch, yaw and roll keep their sign) and `BodyObjects.swift` (`.cpu`). Checked
  on a device against the 0.10.21 build of the same account: the same matches,
  cover shares and head angles identical, expression values within 0.02. App
  size on the phone grows by about 10 MB, as the package ships
  `MediaPipeTasksCommon` as a dynamic framework. Controller update: yes. Take
  the three files from `native-samples/`, remove the pod and add the package to
  your target; the page is unchanged.

## [1.3.46] — 2026-12-10

### Mobile

- **Page: two events for 1.3.45's screens.** `type_guide_tips_opened` (`step`)
  when the (i) on a full-access guide screen opens the tips card, once per
  open; `topup_not_picked` (`shot`, `step`) when a camera shot for a type
  already full is left in the grid unpicked. `type_guide_shown` fires as
  before, with `limited` false on the full-access screen. Controller update: no.
- **`native-samples/` brought level with the reference app.** `GroupCrop.swift`
  and the group-crop code in FaceVision, LibraryScan, ScanStore, GallerySettings
  and the controller (1.3.33 on) had never been copied in, nor the environment
  members the scan report reads. A controller built from the folder compiles
  again; a host already on the reference app's files has nothing to do.

## [1.3.45] — 2026-12-10

### Mobile

- **Crops kept across "Load more" (controller).** A further pass is a scan start
  to the host, and the host emptied its per-photo analyses, crop boxes included,
  at every scan start. The grid stays on screen while the pass runs, so a tile
  the web view fetched again meanwhile came back as the full photo, and stayed
  full for the tile cache's five minutes: group photos already cut to the
  shopper showed whole, and the pass's new matches showed whole too. A scan
  start now keeps the analyses (a re-scored photo overwrites its own entry);
  start over and a reloaded page still clear them. Take `GalleryPhotos.swift`
  and `GalleryScan.swift` from `native-samples/`.
- **Page: a guide screen of its own for each empty type with full access.** When
  the search found no selfie, front or side and photo access is full, the empty
  per-type screen shows a guide that keeps the per-type bar: the progress pill,
  the plus menu ("Load more", "Take it now") and Next, off until the type has a
  photo. The heading says none were found, with an (i) that opens the type's
  tips card under it (its good and bad example photos and up to four tips), a
  line pointing at the plus button, and two loading boxes where the photos
  will go. New `photoTypeGuidePage` keys: `<type>NotFoundHeadingTitle`,
  `notFoundSubHeadingTitle`, `tipsButtonLabel`, `<type>TipsTitle`,
  `<type>Tip1` to `<type>Tip4`. With limited access the guide with its camera
  button shows as before (`FULL_ACCESS_TYPE_GUIDE`). Controller update: no.
- **Page: "Take it now" stays on when the type is full.** The plus menu's camera
  row is on offer on every per-type screen, a full one included. A shot for a
  full type is not picked for the user: it lands in the grid, and a tap on it
  swaps it in (`TAKE_WHEN_FULL`). Controller update: no.
- **Page: "Load more" says when it found nothing of the type on screen.** With
  full access, a pass that brings no photo of the current screen's type shows
  "We couldn't find any recent front-view images of you. Please take them live."
  (selfie and side have their own lines: `pickerPage.searchMoreNoneSelfieText`,
  `searchMoreNoneFrontText`, `searchMoreNoneSideText`). Finds of other types do
  not count. Event `load_more_type_count` (`step`, `found`)
  (`LOAD_MORE_NONE_NOTICE`). Controller update: no.

## [1.3.44] — 2026-12-10

### Mobile

- **Seated photos read in depth (controller).** A front or side the flat joint
  rule read as standing, about to get a tier, gets a second look from Vision's
  3D body pose: a thigh swung more than 55° from the line down the torso, or a
  knee bent tighter than 55°, means sitting and the photo gets no tier, so it
  is never pre-selected and, with `HIDE_UNUSABLE_TILES`, not shown. The flat
  rule misses a seated person shot from above, or sitting high with the legs
  hanging, since both project straight legs. Runs only on tier candidates,
  about 150 ms each on a Mac. On 23 labelled sets (784 photos, 337 Tier A or
  B candidates the flat rule passed): 23 lose their tier, 8 seated, 13 bent
  over, 2 standing (`sittingDepthEnabled`, `sittingDepthKneeAngle`,
  `sittingDepthThighAngle`; reason "sitting (depth)", readings `sittingDepth`,
  `kneeAngleDepth`, `thighAngleDepth`).
- **Swap on tap.** On a per-type screen whose slots are full, a tap on another
  photo of that type swaps out the oldest hand pick and picks the tapped one,
  which is analysed like any pick; before, the tap did nothing until a photo
  was unticked. A type whose picks are all locked shows the "enough photos"
  notice instead. The tiles of a full type stay live. Event `photo_swapped`
  (`SWAP_ON_FULL`).
- The full-access button and the plus menu's add row read "Load more"
  (`pickerPage.searchMoreButtonText`); with limited access the row keeps
  "Choose from camera roll" (`addMenuAddPhotos`).
- **"Search more photos" reaches further back.** Once a pass reports no iCloud
  photo left, the button stays and a tap asks the host for six more months
  than the last pass, while a whole six months still fits under 36, the most
  a host accepts. Leftovers first, then older. An empty pass is silent while
  there is still something to try; the "nothing more" notice comes only when
  no further six months fit and nothing is left
  (`SEARCH_MORE_WIDENS`, `SEARCH_MORE_MONTHS_STEP`, `SEARCH_MORE_MONTHS_MAX`).
  The host needs nothing new: it scans the window it is sent. Events
  `search_more_tapped` gain `months` and `widened`, `load_more_started` gains
  `monthsBack`.
- **Page: the selfie screen's guide is easier to fill.** The face oval is wider (0.72 of the
  screen, from 0.58) and sits a little lower, so the face fills it at a normal selfie distance
  instead of at arm's length. The guide lines are thinner and fainter; in a dark room the area
  around the oval goes half white instead of near-opaque, so the camera view stays visible (the
  capture flash still lights the photo). The caption pill sits lower, just above the home
  indicator, and keeps its old place only when the fallback shutter is on screen. The screen
  is otherwise as before: full-screen camera, no button, the photo taken on its own once the
  face holds in the oval. Controller update: no.
- **Page: the camera opened for a second selfie, or for a front or side, no longer shows a
  zoomed preview on iPhone.** The per-type camera asks for an upright 3:4 stream; iPhone
  reports that size in the stream's settings but delivers the frames wide (1920×1440), so
  the upright preview cropped them to about 1.8 times and the saved shot was a wide frame
  with the face small. The page now judges the shape from the first frame itself and, when
  it comes wide, reopens the camera once with the sides swapped, as it already did for
  Android from the settings (`CAMERA_PORTRAIT_RETRY_ON_FRAME`; the console and host log
  note "frames … reopening swapped"). A selfie asked for from a per-type screen or a guide
  opens square, as the matching selfie does, which phones answer exactly
  (`TOPUP_SELFIE_SQUARE`); fronts and sides keep 3:4. Controller update: no.

## [1.3.43] — 2026-12-09

### Mobile

- **Screens to the design.** The selfie is a full-screen camera: round back
  and help buttons, thin lines across the view that open around the face and
  light up when it fits, one caption pill ("Face the camera", "Hold still",
  "Got it"), and no button: the photo is taken on its own once the face has
  held for a second and a half, with a white flash before the next screen. A
  round shutter appears only when the face guide cannot start. The gender and
  height screens put their heading in the middle with their content; the
  ruler is taller with feet-and-inches labels, the unit toggle is a pill, and
  an out-of-range height replaces the button with the message. Every progress
  ring runs from a light tint to the brand colour. The per-type screens show
  an empty circle on each photo that can still be picked, a fixed line above
  the bottom bar, "Build" on the last screen, and "Looking for photos of you on
  your iPhone" while a type is still empty during the search.
- **Copy and style defaults.** The powered-by line, the intro slides' hint and
  footer, the height subheading and the guide screens' footer are empty by
  default; the privacy line no longer shows under the gender and height
  buttons, nor the not-uploaded line under the Muse preview's Done. New keys:
  `selfiePage.captionFaceCamera`, `captionHoldStill`, `captionGotIt`,
  `helpLabel`; `pickerPage.footerText`. Buttons default to 16 px semi-bold:
  a host that set only `buttonFontSize` keeps its size and gets the new weight
  (`style.button.buttonFontWeight` sets it).
- **Selfie camera in 9:16.** The full-screen selfie asked the camera for a
  square stream, of which a tall screen showed only a strip, about 2.2×
  zoomed, so the guide asked everyone to move farther. It now asks for 9:16,
  which covers the screen with little crop and the same horizontal field of
  view; the stored selfie is 9:16, whole frame (`SELFIE_STREAM_TALL`).
- **Three frames every time.** The automatic shot now waits for the two silent
  frames as well as the hold, up to 3 seconds, so the host always gets three
  (`KYC_GALLERY_AUTO_CAPTURE_WAITS_FRAMES`). Leaving the screen during the
  "Got it" moment no longer hands the photo back.
- **Steady headings on the per-type screens.** Unticking a photo no longer
  swaps the heading for "One more … would help" and drops the line under it;
  the screen keeps its heading whatever is ticked (`STEP_SHORT_HEADING` off).
- **The selfie pill names the wait.** "Preparing face guide…" while the
  guide's model loads, and the guide-unavailable line once the shutter button
  is shown instead; before, both read "Face the camera" with nothing able to
  take the photo (`SELFIE_CAPTION_STATES`; keys `selfiePage.guidePreparingCaption`,
  `guideUnavailableCaption`).
- An empty `common.privacyNote` hides the line wherever it would show.

## [1.3.42] — 2026-12-09

### Mobile

- **Guide group renamed.** `typeGuidePage` is now `photoTypeGuidePage`, both
  the text group under `content.galleryPick` and the root image block
  (`goodPhoto`, `badPhoto`). The old name is still read as the new one
  (`TOPUP_PAGE_ALIAS`).
- **Camera text per type.** The "Take it now" camera's group is now
  `topUpCameraPage` (`topUpPage` is still read as it, `TOPUP_PAGE_ALIAS`). New
  names with no default: `selfieHeadingTitle`, `frontHeadingTitle`,
  `sideHeadingTitle` for the opening heading, and `selfieButtonText`,
  `frontButtonText`, `sideButtonText` for the button; unset, the generated
  heading and `buttonText` show as before (`TOPUP_COPY_PER_TYPE`). The
  countdown label is `topUpCameraPage.countingButtonText`, no longer read from
  `capturePage`.
- **Docs:** the text groups and names that are accepted but not shown in the
  current build are listed as such (`landingPage`, `capturePage`, the one-grid
  and old scanning names in `pickerPage`).

## [1.3.41] — 2026-12-08

### Mobile

- **Per-type screen headings reworded.** Selfie: "The clearest selfie is
  chosen." / "Swap it if another shows your face better." Front: "Your best
  full body photos." / "Swap any for one in fitted clothes that shows your
  whole body." Side: "Check these are you." / "Swap any for one that shows
  your whole body from the side." (`pickerPage.selfieStepHeadingTitle`,
  `…StepSubHeadingTitle` and the front and side pairs.)

## [1.3.40] — 2026-12-08

### Mobile

- **Intro slides reworded.** The five lines now read: "First, take a selfie.
  It's what finds the photos of you." / "Then allow access to your photos. They
  never leave your iPhone." / "Screenshots and anything private are never
  looked at." / "Your selfie finds the photos of you, right on your iPhone." /
  "You choose which ones to use, and only those are sent." Android says
  "phone" for "iPhone" (`libraryIntroPage.slide1Text` … `slide5Text`).

## [1.3.39] — 2026-12-08

### Mobile

- **The plus opens a menu, not a sheet.** The bar's plus now opens a card just
  above the bar with one row per way to add a photo, each a direct action:
  "Choose from camera roll" (Search more with full access, Load more with
  limited, only when there is something to fetch) and "Take it now" (the camera
  for this type, only while the type is still short). The plus reads as an X
  while the card is open; a tap on it, or anywhere outside the card, closes it
  (`GalleryAddSheet`). The card's rows and its X did not act in 1.3.38: the
  gallery lives in a shadow root, and the page-level listener saw every tap as
  one on the host. A clear backdrop inside the gallery takes them now.
- **Bar sizes from the design.** Pill and Next share the bar's width equally,
  both 48 px tall; the pill's ring is 30 px with a 15 px bold percent beside
  it; the plus is a 48 px circle between them.

## [1.3.38] — 2026-12-08

### Mobile

- **"Search more photos".** With full photo access, a button under the grid and
  on a type's guide screen after a scan that left iCloud photos unreached
  (`skipped.cloudLeft` on `onGalleryScanComplete`). A tap runs a further pass
  with the same selfie; the ring shows it and the picker locks as for a
  load-more. The button hides once a pass reports nothing left
  (`SEARCH_MORE_ENABLED`).
- **Matches are not downloaded again.** The controller keeps the last scan's
  matches for the email, with their scores and analyses, and a later scan sends
  them again without a download when the scan store's face vectors for the
  photo still match the selfie, a new selfie included. A further pass thus
  spends its 90 seconds on the photos left (`cloudReplayMatches`; the report
  counts `cloudReplayed`; the trail reads "replayed from the last scan").
- **Full downloads go to what the user still lacks.** The 320 px small copy's
  shoulders and face angle now say front, side or unsure before the full
  download (`cloudTypeFromPreview`). Full downloads come from a pool by need:
  sides first while fewer than `cloudSideEnough` (4) are in, then selfies,
  unsure ones and fronts still wanted, clear fronts last once `cloudFrontEnough`
  (10) are in, and with `cloudFrontSkipWhenEnough` not fetched at all, left for
  a later pass (trail "looks like a front and enough fronts are in"; the report
  counts `cloudFrontsSkipped` and `cloudPreviewLooks`). A clear front is wide
  shoulders with the face turned under about 20° (`cloudPreviewFrontYaw`);
  anything in between is unsure and fetched like a side. Small copies run on
  their own queue, full copies on another, each as many at a time as before.
- **Bottom bar on the per-type screens.** Selfie, front and side get a
  three-part bar: a grey pill with a small ring and the percent beside it (the
  scan while it runs, then the step progress), a round plus that opens a
  bottom sheet of cards ("Take a photo" for this type, only while the type is
  still short; "Add photos", which is Search more with full access or Load more
  with limited, only when there is something to fetch; the picked card is
  outlined and a Continue button does it; a tap outside closes it,
  `GalleryAddSheet`), and the Next or Continue button. On those screens the ring leaves
  the heading, and the wide "Take it now" and the more-photos buttons under
  the grid go. The searching and build screens keep the ring by the heading
  (`BOTTOM_BAR_V2`). The ring component takes a size and a percent switch.

## [1.3.37] — 2026-12-08

### Mobile

- **Swipe slider: no give past the ends.** Dragging right on the first slide or
  left on the last used to move the strip a little, like a rubber band; it now
  stays put.

## [1.3.36] — 2026-12-08

### Mobile

- **The ring shows no percentage.** The number inside the progress ring is off
  (`RING_SHOW_PERCENT`); screen readers still get the value.
- **The iCloud pass ends at its 90 second limit, whatever is still queued.**
  A photo whose face was too small was fetched bigger inside the pass, up to 30
  seconds each on mobile data, and 41 of those stretched one scan to ten minutes.
  Past the limit no bigger copy is fetched and the photo counts as face too small
  (`cloudHardStop`; the report counts `cloudLargerSkipped`). The limit itself is
  unchanged: 30 seconds after the local pass, 90 while a confirmed photo is
  still coming down.

## [1.3.35] — 2026-12-08

### Mobile

- **The scan ring keeps its last 5% for the end checks.** The counted part
  (photos and downloads) runs to 95%; the ring sits there while the host runs
  its end-of-scan checks and reads 100% with scan complete. In 1.3.34 it read
  100% through those checks (`RING_SCAN_CAP`).

## [1.3.34] — 2026-12-08

### Mobile

- **iCloud downloads go to the best thumbnails first.** A library mostly in
  iCloud could pass more candidates than the per-scan cap allows, and the cap
  was spent newest first, so older full-length photos the scan had found before
  were never fetched. Selfie-shaped thumbnails and a lone person at least 0.6 of
  the frame tall still start at once; a shorter lone person (0.4 to 0.6) waits
  until the local pass ends and starts tallest first in the room left
  (`cloudStrongFirst`, `cloudStrongLine`). The report counts them
  (`cloudDeferred`, `cloudDeferredStarted`) and the trail says
  "weak candidate, no room left under the cap" for the ones not reached.
- **Mobile data cap raised** from 100 to 200 downloads per scan, the same as
  Wi-Fi (`cloudDownloadCapMobile`). Small copies are fetched first and are cheap.
- **Slow link stop.** After three small-copy downloads in a row time out or
  fail, no more downloads start, the ones still queued are dropped, and the scan
  ends without the wait after the local pass, so the user can go on with what
  was found (`cloudSlowLinkEnabled`, `cloudSlowLinkTimeouts`). The report says
  `cloudSlowLink` and when (`cloudSlowLinkAtMs`); the trail reads "link too slow,
  downloads stopped".
- **One place for progress.** The ring right of the heading shows the scan
  while it runs, on the searching screen and the per-type screens alike, and the
  footer's bar and "still looking" lines are not shown meanwhile; once the scan
  is complete the ring counts the per-type screens as before
  (`RING_SCAN_PROGRESS`). The ring is its own component, `GalleryProgressRing`.
- **Build screen ring.** The same ring beside "Creating your Muse" fills on a
  clock, fast at first and slower near the end, to 95% over 2 minutes, and sits
  there if the Muse takes longer. When the Muse arrives it jumps to 100% and
  holds 0.6 s before the Muse shows (`BUILD_RING`, `BUILD_RING_SECONDS`,
  `BUILD_RING_CAP`, `BUILD_RING_HOLD_MS`). The build itself is unchanged.

## [1.3.33] — 2026-12-07

**Page and controller.** The controller update replaces `FaceVision.swift`, `GallerySettings.swift` and `GroupCrop.swift`.

### Changed

- **Controller (iOS sample): the edge crop never cuts into the shopper.** With a friend's body
  reaching past the shopper's shoulder, or the shopper's arm around the friend, the cut fell
  inside the shopper and took an arm. The cut now stays outside the box around the shopper's
  joints plus the tight box's side margin (`uploadCropSideMargin` 0.15): it moves out to the
  shopper's edge and keeps the slice of the friend the tight box would keep too, with the full
  height and the far side as before. On the 22 group photos, 32 of 56 people with a body read
  still get an edge crop, 29 of them with the cut moved out. Trace: `edge` ends in "cut moved out to the
  shopper's box". The edge crop also drops the full height: it keeps the tight box's rows, the head
  room above the joints and face and the foot room below (`uploadCropEdgeFullHeight` off; on, the
  full height), since a shopper at the side of a 3:4 photo went up as a strip near 1:5 tall, which
  the build service refused. And the box that is shown and sent is now checked before it is kept:
  it must hold the shopper's face and every read joint, else the tight box goes, or the whole photo
  (trace `uploadCropRefused`), so no rule can send a cut shopper again. Controller update: yes,
  `GroupCrop.swift`, `FaceVision.swift`, `GallerySettings.swift`.
- **Page: unusable fronts and sides are hidden from the per-type screens.** A photo the host
  marked `usable: false` (sitting, lying down, gated, torso unread, under 0.45) was shown faded
  at the bottom and could never be pre-selected; with the user picking by hand it only
  confused. Hidden now (`HIDE_UNUSABLE_TILES`; off shows them faded as before). Controller
  update: no.
## [1.3.32] — 2026-12-07

**Page and controller.** The controller update replaces `BodyScore.swift`, `FaceVision.swift`,
`GalleryPhotos.swift`, `GalleryScan.swift`, `GallerySettings.swift`, `GroupCrop.swift`,
`LibraryScan.swift`, `ScanReport.swift`, `ScanStore.swift` and `ViewController.swift`, and adds the Info.plist key
`PHPhotoLibraryPreventAutomaticLimitedAccessAlert`.

### Added

- **Controller (iOS sample): "Load more photos" under limited access no longer ends the
  app.** The picker call, `presentLimitedLibraryPicker(from:completionHandler:)`, is an
  extension on `PHPhotoLibrary` from the `PhotosUI` framework. The source imports
  `PhotosUI`, but Swift links a framework only when one of its own symbols is used, and
  an extension method is not one, so the project never linked it; at run time the call
  threw `unrecognized selector` on the main thread and the app ended, seen by testers as
  a freeze. The project now links `PhotosUI` (`-framework PhotosUI` in Other Linker
  Flags, both schemes); an app that copies the Swift files must link it too. Also: the
  host refuses to present the picker while another sheet or alert is still up, and
  tells the page (`onGalleryPickMore` `{ state: "blocked", reason }`), reporting each
  picker it does open (`state: "opened"`); the page records `pick_more_blocked` and
  `pick_more_opened`, and the scan summary and report carry `pickMoreOpened` and
  `pickMoreBlocked`. The app sets `PHPhotoLibraryPreventAutomaticLimitedAccessAlert`
  so iOS's own "Select More Photos / Keep Current Selection" alert is not shown; the
  page's button is the one way to add photos.
  Controller update: yes, `ViewController.swift`, `GalleryPhotos.swift`,
  `LibraryScan.swift`, the Info.plist key and the `PhotosUI` link.
- **Controller (iOS sample): a hand behind the back no longer reads a profile as a loose
  garment** (`profileArmBehindCut`, `profileArmBehindOffset` 0.30, `profileArmBehindBand` 1.3).
  A true profile reads its torso from the body's depth, the whole silhouette at the torso rows.
  A forearm held behind the back, or out in front, sits inside that silhouette, so it was counted
  as depth and the photo was filtered as loose (torso fit 0). Now an arm whose wrist sits 0.3
  torso lengths or more from the neck-to-hip line has its forearm band, 1.3 times the usual arm
  band since a hand pressed to the back pulls the shirt out with it, left out of the depth rows,
  as the arm bands are left out of the width read; the near arm hanging at the side is inside
  the outline and stays. A 90° profile with a hand behind the back, read loose at depth 0.72
  before, reads 0.51 (fitted, Tier A). On the labelled sets, 784 photos: 4 standing people with
  arms forward or out move from loose to fitted (one of them a hoodie the backend labels loose),
  3 move from Tier B to A, and 2 bent 37° into a dishwasher (already flagged as leaning) move
  from A to B; no other verdict changes. The report's body readings add `armBehind`.
  Controller update: yes, `GallerySettings.swift`, `BodyScore.swift`.
- **Controller (iOS sample): a shopper at the edge of a group is sent with the view, not a tight
  box** (`uploadCropEdge`, `uploadCropEdgeBodyLine` 0.12, `uploadCropEdgeGap` 0.02,
  `uploadCropEdgeOverlap` 0.25). When every other body in a group photo stands on one side of
  the shopper, the shown and sent crop is now the photo cut at that side only: full height, out
  to the far edge, the ground and the view kept, a friend's hand on the shoulder left in. A
  column of the photo counts as a body when a person's mask fills more than 0.12 of its height,
  so an arm across a shoulder is not a body; scanning out from the shopper's centre, the first
  column that is someone else's body is the cut, with 0.02 of the width kept clear before it.
  Bodies on both sides, or a body over more than a quarter of the shopper's own columns (someone
  in front or behind), keep the tight box of 1.3.30. With five or more people, the ones Vision
  could not separate count as bodies too. Nobody's body beside at all (people too small or far
  behind to cross the line) sends the photo whole. Read from the masks the group route already
  has, about 5 ms a photo on a Mac. On 22 group photos with 61 faces: 36 edge crops, 25 tight.
  `trace["groupCrop"]["edge"]` in the scan report says what was read. Controller update: yes,
  `GallerySettings.swift`, `GroupCrop.swift`, `FaceVision.swift`.
- **Controller (iOS sample): iCloud-only photos are downloaded for a person 0.4 of the frame
  tall, not 0.6, and the report says why a thumbnail was refused** (`cloudPersonHeight` 0.4).
  A photo with no copy on the phone is judged on the 120 px thumbnail the phone keeps, and was
  downloaded only when one person stood at least 0.6 of the frame tall; the scan's own body gate
  accepts a span of 0.4, so about half of good full-length photos never left iCloud (on 730
  labelled head-to-toe photos the old line passed 56%, the new one 89%; one client's library
  had 1753 of 2701 photos refused this way, among them a 45° side the limited-access scan then
  matched and picked). The download caps are unchanged. The trail entry `noImage:thumbnail`
  now carries `thumbPx`, `people`, `tallest` and `faces` and its `why` names the reason (nobody
  found, several people, a person under the line, no face), `cloudPreviewRejected` names the
  reason the same way, and the summary adds `cloudThumbnailOut { nobody, several, short }`.
  The scan store's `cloudThumbnail` and `cloudSmallCopy` records now carry the gate values they
  were judged with and go stale on their own when those change, so no `rulesVersion` bump is
  needed: on the first scan after this update every iCloud skip is judged again on its
  thumbnail, downloaded if it now passes, and matched; stored candidates and the other
  verdicts are kept. Controller update: yes, `ViewController.swift`, `FaceVision.swift`,
  `LibraryScan.swift`, `ScanStore.swift`.
- **The photo-library permission is reported.** The host sends `onGalleryPhotoAccess
  { level, prompted }` once it has asked and before any scan work: `level` is `full`,
  `limited` (Select Photos) or `denied`, and `prompted` says whether the system prompt
  was shown this time or the answer was already on file. The page records it as the
  `photo_access` event and shows nothing. The same `access` object rides on
  `onGalleryScanComplete`, so the scan report carries it, and the scan summary adds
  `photoAccess` and `photoAccessPrompted`. Before this, the level could only be read
  back from `limited` on `scan_complete` and `denied` on `scan_failed`, after the scan.
  Controller update: yes, `GalleryScan.swift`, `LibraryScan.swift`, `ScanReport.swift`,
  `ViewController.swift`.

### Changed

- **Page and controller: photos fill their tiles, and a cropped photo sits on a blurred fill.**
  Tiles showed each photo whole on white, so a 3:4 photo in a 4:5 tile had bars at the sides
  and a cropped group photo (tall and narrow, 1.3.30) had wide ones. Now a photo fills its tile
  edge to edge, trimmed 3% at the top and bottom when its shape differs, as a camera shot
  already did. A photo the controller shows and sends as its crop is instead shown whole over
  the same thumbnail drawn once more behind it, stretched to the tile, blurred 6 px and dimmed
  to 70% (`BLUR_TILE_FILL`); for that the match carries `cropped: true` on
  `onGalleryMatchFound`. Per-type screens, the grid and the picks row alike; tile sizes do not
  change. Display only: nothing sent changes, no new request to the host. Controller update:
  yes, `LibraryScan.swift` (without it a cropped photo fills its tile like the rest).
- **Page: each per-type screen opens at the top.** Next and Back kept the scroll position of
  the screen before, so a long front list left the side screen half-way down. The content
  area is scrolled back to the top when the step changes. Controller update: no.
- **Page: the selfie screen waits for the scan.** Its tiles and Next are held until
  the scan ends, so the front and side screens are never seen while the scan runs,
  and Continue no longer stops a running scan (`SELFIE_STEP_WAITS_FOR_SCAN` on,
  `CONTINUE_STOPS_SCAN` off; the `scan_stopped_by_continue` event stays defined but
  does not fire). The pre-selected front and side picks can be unticked and swapped
  for another of their type, like the selfie (`LOCK_PRESELECTED_BODY` off; the
  `lockedPickNotice` line is not shown). Controller update: no.
- **Page: a "Load more photos" pass locks the picker like the first scan.** The
  progress bar and count show, tiles, Next and Continue are held until the pass
  ends, and the screen then returns as it was with the new photos merged in
  (`LOAD_MORE_LOCKS_PICKER`). Photos judged earlier are not scanned again; the
  pre-selection fills only empty slots from the new photos and never swaps a tick.
  Controller update: no.

## [1.3.30] — 2026-12-04

**Page and controller.** The controller update replaces `GallerySettings.swift`,
`FaceVision.swift`, `GalleryPhotos.swift`, `GroupCrop.swift`, `LibraryScan.swift` and
`ViewController.swift`; the page works with the 1.3.29 controller too.

### Added

- **Controller (iOS sample): a library photo scored from its group crop is shown and sent as
  that crop** (`uploadCropEnabled`, `uploadCropGroupOnly`, `uploadCropShown`, `uploadCropMaxPixels`
  4096, `uploadCropJPEGQuality` 0.92). The build service takes the largest person in the frame,
  so a photo with someone closer to the camera builds the wrong body. A photo with other
  people in it that passed through the group route (`groupCropEnabled`) now keeps a crop box,
  as four fractions of the frame with the photo's analysis: the box around the shopper's joints
  and face with `uploadCropSideMargin` 0.15 each side, `uploadCropHeadRoom` 0.10 above and
  `uploadCropFootRoom` 0.06 below (`uploadCropTight`; off, the wider 3:4 scoring crop), so the grid tile, the
  full view and the build screen all show the shopper alone from the first load, and the
  upload cuts the same box out of the full-size file (long side capped at 4096 px) as a JPEG
  with `original: false` and `cropped: true`. No Vision work is added and no crop is held in
  memory: tiles are cut from the photo library's own render at the size the tile needs. The
  crop carries the file's own camera metadata, upright; depth data does not survive, so a
  photo that needs it should be sent whole (switch off). A photo of the shopper alone, a
  selfie, a camera shot and a Live Photo's video are unchanged; any failure shows and sends
  the photo whole. `uploadCropGroupOnly` off also crops a shopper alone under
  `uploadCropWhenNarrowerThan` 0.6 of the frame wide (box under the matched body's head,
  `uploadCropSideMargin` 0.15, `uploadCropHeadRoom` 0.10, `uploadCropFootRoom` 0.06); that
  rule cropped nearly every full-length photo, since a standing person is 0.3–0.5 of a
  portrait frame wide, so it is off. `uploadCropShown` off keeps the crop to the upload. The
  page needs no change to show the crop (`SHOW_UPLOAD_CROP` stays off). Not yet checked
  against the build service.
  Controller update: yes, `GallerySettings.swift`, `GalleryPhotos.swift`, `FaceVision.swift`,
  `LibraryScan.swift`, `ViewController.swift`.
- **Page: a photo the host sent up cropped is known to the page.** `onGalleryFullImage`
  may carry `cropped: true`; the page records it and leaves the original-file analytics flag
  alone for such a photo. Switch `SHOW_UPLOAD_CROP` (off) would reload the tile from the host
  under a fresh URL for a host that crops only at upload; the iOS host serves the crop itself,
  so it stays off. Controller update: no.

### Changed

- **Page: the per-type picker tiles match the design.** Tiles are 4:5 with small
  rounded corners, four to a screen, each photo shown whole and fading in as it
  loads; a ticked tile is outlined and carries a smaller tick. The front and side
  guide buttons read *Next* like the selfie guide (`typeGuidePage.frontButtonText`,
  `sideButtonText`). The "how the search works" loop before photo access runs faster
  (one pass in 12 s instead of 30 s). Controller update: no.

## [1.3.29] — 2026-12-03

**Page and controller.** The controller update replaces `GallerySettings.swift`,
`BodyScore.swift`, `FaceVision.swift`, `LibraryScan.swift`, `ScanStore.swift` and
`ViewController.swift`; the page works with the 1.3.26 and 1.3.21 controllers too.

### Added

- **Controller (iOS sample): the library scan gives a photo with no face the same second look
  at the head** (`scanFaceRetryEnabled`, `scanFaceRetryPersonHeight` 0.2). On the labelled sets
  23% of the side photos were skipped as "no face": a true profile's face is 60–90 px on the
  scan render and the face finder misses it. Now, when the render shows no face, a cheap person
  read runs first; if someone stands at least a fifth of the frame tall (a person side-on reads 0.2–0.5
  tall), the body pose runs, and with
  a nose and an eye seen the head is cut from the largest copy on the phone (never iCloud),
  enlarged to `captureFaceRetryPixels` and searched again. A face found there reads its vector
  from that crop and goes through the match, the session rescue and the gates like any other;
  a photo passes on its face, never on the body alone, and no face on the crop is still "no
  face". The scan store remembers the second look as `noFaceChecked`; a "no face" stored by an
  earlier scan is looked at once more on the next scan, then kept. The scan summary adds
  `faceRetried`, `faceRetryFound` and `faceRetryMatched`, and the console notes each face
  found this way. The pose read for the second look runs again later on the same photo when a
  face is found, so a photo that passes costs one extra pose; a photo of nobody costs one
  person read. Controller update: yes, `GallerySettings.swift`, `FaceVision.swift`,
  `LibraryScan.swift`, `ScanStore.swift`, `ViewController.swift`.
- **Controller (iOS sample): a 45–70° side whose torso could not be read gets a usable tier**
  (`sideTorsoNeutralEnabled`, `sideTorsoNeutral` 0.5). Turned that far, the near arm lies over
  the torso and the torso rows stop at the arm, so the torso read nothing and the photo got no
  tier (`torsoUnreadNoTier`): 34 of the 214 labelled sides. Now such a side that stands head to
  toe with its legs read, and nothing else gating it, takes a neutral torso and Tier B at most,
  so the picker takes it when no Tier A side is left for the slot and never over one. True
  profiles keep their depth read; sitting, gated and loose-garment photos are unchanged.
  Controller update: yes, `GallerySettings.swift`, `BodyScore.swift`.
- **Controller (iOS sample): a side the selfie cannot place is matched against the shopper's
  other matched photos** (`matchedFaceRescueEnabled`, `matchedFaceRescueDistance` 0.55). Every
  photo was held against one face, the selfie, a front view; a side against a front is the face
  model's worst case, and a side turned 60° or more passed on only 11 of 57 on the labelled
  sets. A side kept for the session rescue (under 0.80, a full score) that finds no session
  anchor is now held against the nearest face among the photos the scan matched under the cut
  (clean faces, never one rescued itself); under 0.55 to one of them it joins the matches, sent
  with the held-back matches and its real distance, the scan report marking it `rescuedBy` the
  match with "matched-face rescue". Still a face match: body and clothes play no part. On the
  labelled sets a person's own sides pass 111 of 186 (85 on the selfie alone), sides turned 60°
  or more 28 of 57, and other people's 0 of 670. The 0.80 band itself must not be opened this
  way (other people's sides would pass 223 of 480), so the session anchor keeps that role. The
  scan summary adds `matchedFaceRescued`. Controller update: yes, `GallerySettings.swift`,
  `LibraryScan.swift`.
### Changed

- **Page: the picker is three screens, one per photo type.** After the selfie the
  flow shows the selfies found so far (1 of 3) under "Which selfie do you like
  best?", filling while the scan runs with the progress bar and count in the
  footer; tiles are live from the first match, and Next enables at one tick. Next
  shows the fronts (2 of 3), then the sides (3 of 3), each needing two ticks;
  Continue on the side screen starts the upload and the build. Continue while the
  scan still runs builds with the photos in hand and stops the scan (`GALLERY_RESET`
  is sent; later scan messages are ignored). Back steps to the previous screen;
  Back on the first starts over. The scan-end pre-selection fills only the slots
  the user has not ticked. A type the scan never found shows a guide in place of
  its grid once the scan has ended (a good and a bad drawn example, one line, a
  button that opens the camera for that type, *Load more photos* with limited
  access); a type with some but not enough keeps its grid, and its one button
  switches from Next to *Take it now — <type>* once the scan has ended. The
  camera returns to the same screen once the type has what it needs. The grid
  is two columns of rounded tiles, and a ticked tile shows a tick, no number.
  With no match at all the user walks the three guides in turn; the
  five-shot camera fallback is not used. Switch `PICKER_PER_TYPE` (off restores
  the single grid and the fallback). Text keys `pickerPage.stepLabel`,
  `nextButtonText`, `continueButtonText`, `selfieStepHeadingTitle`,
  `selfieStepSubHeadingTitle`, `frontStep*`, `sideStep*`, and the new
  `typeGuidePage` group; events `picker_step_shown`, `picker_step_next`,
  `picker_step_back`, `type_guide_shown`, `type_guide_camera_opened`,
  `scan_stopped_by_continue`, plus a `step` property on `photo_selected`,
  `photo_deselected` and `topup_opened`; `previewPhase` values `pickerSelfie`,
  `pickerFront`, `pickerSide`, `guideSelfie`, `guideFront`, `guideSide`.
  Controller update: no.

## [1.3.26] — 2026-12-02

**Page and controller.** The controller update replaces `GallerySettings.swift`,
`BodyScore.swift`, `FaceVision.swift`, `LibraryScan.swift`, `GalleryPhotos.swift`,
`ScanStore.swift` and `ViewController.swift` (and the Kotlin files of the same names, plus
`GalleryScan.kt`); the page works with the 1.3.21 controller too.

### Added

- **Page: a "how the search works" screen** after the height question and before
  the selfie. A grid of placeholder tiles in which one photo appears and is ticked, on
  a loop, under "Finding your photos happens on your phone." and "Nothing is sent
  anywhere until you choose what to use.", with a note that the phone will ask for
  photo access next. Back returns to the last question, Continue goes to the selfie.
  Behind `SHOW_LIBRARY_INTRO`; text keys `libraryIntroPage` (`headingTitle`,
  `subHeadingTitle`, `gridLabel`, `buttonText`, `footerText`); events
  `library_intro_shown`, `library_intro_continued`, `library_intro_dismissed`.
  Controller update: no.

### Changed

- **Page and controller (iOS): only an accepted camera shot is stored and counted**
  (`captureKeepsAcceptedOnly` in `GallerySettings.swift`, `TOPUP_COUNT_ACCEPTED_ONLY` on the
  page). The host stores a shot's bytes before judging it and had no way to drop one, so a
  refused shot (not the shopper, gated, untyped, not head to toe, someone else in it) kept one
  of the twelve capture slots until the flow reset; after twelve refusals the host answered
  "store-full" while the page still showed none taken. The page, for its part, counted a shot
  it then refused itself. Now a refused shot leaves the host's capture and analysis stores at
  once and the page's count, so the limit of twelve is the accepted shots. Notices are
  unchanged. Controller update: yes, `GallerySettings.swift`, `GalleryPhotos.swift`.

### Fixed

- **Page: a tile's score badge, id, pick number or info button drew over the picker's notice.**
  The notice sits in the pinned strip under the header, which stacked at 1; the badges stack at
  1 and 2 and come later in the page, so they painted on top. The strip now stacks at 3.
  Controller update: no.
- **Controller (iOS and Android samples): a side taken with the flow's camera is accepted as
  the shopper under 0.80, and a camera shot with no face gets a second look at the head**
  (`captureSideRescueEnabled`, `captureFaceRetryEnabled`, `captureFaceRetryHeads` 2.5,
  `captureFaceRetryPixels` 1000). Few libraries hold two sides, so most shoppers take theirs
  with the flow's camera, and a profile reads 0.60–0.78 against the selfie even when it is the
  shopper: the identity check from 1.3.19 refused it as "not the person in the selfie". A shot
  typed as a side by its shoulders now passes under `sessionRescueMaxDistance`, since
  the selfie was taken in this same flow, by the same hands, minutes before; fronts and selfies
  keep the cut. A shot the face finder found no face in (a 90° profile, face about 100 px
  wide) was refused untyped; now, when the body pose sees a nose and an eye, the head is
  cropped from the shot, enlarged and searched again, and a face found there goes through the
  identity check and the gates like any other. On 50 labelled sides with no face found, the
  second look finds one on 22; the rest are back views or heads too small. No face on the
  second look still refuses the shot. The same head crop is read when the face was found but
  its vector lands over the cut: on a full-length shot the face is 60–90 px and its points
  often collapse (eyes a few px apart), which throws the vector off; the enlarged crop holds
  them, and the nearer distance counts. A shot whose face the landmark read misses is typed
  by its shoulders instead of refused untyped. A refused shot logs both distances and the cut.
  A camera side the face read still cannot place but reads under 0.95
  (`captureSideStrangerDistance`), most often the shopper at a full 90° where half the face is
  hidden and the rest is 80 px wide, is refused with "we couldn’t match this face to your
  selfie, turn your eyes a little toward the camera" (`captureSideFaceWhy`); a 70–80° turn
  reads fine. At 0.95 and over, or with no read, the notice stays "not the person in the
  selfie", as for fronts: on the labelled sets the shopper's own 90° sides sit under about
  0.90 and other people's mostly over it.
  `sessionRescueMaxDistance` is 0.80 (was 0.75), for the scan's session rescue and the camera
  side alike: a 90° profile taken in the flow read 0.76 on the head crop. On the labelled sets a
  person's own sides pass at 79% (72% at 0.75) and other people's at 15% (6%); the scan's
  anchor rule (a sure match within two minutes, same clothes) and the camera's own session
  bound the latter. On Android a no-face shot used to be typed from the body
  alone, with no identity check; it is now refused as on iOS. Controller update: yes,
  `GallerySettings.swift`, `GalleryPhotos.swift` (and `GallerySettings.kt`, `GalleryScan.kt`).
- **Controller (iOS, Android and web hosts): a side just past the face cut is kept when
  the same session holds a sure match** (`sessionRescueEnabled`, `sessionRescueMaxDistance`
  0.80, `sessionRescueAnchorDistance` 0.50, `sessionRescueWindowSeconds` 120,
  `sessionRescueOutfitDeltaE` 20). A 90° profile often reads 0.60–0.78 against the selfie,
  just over the cut of 0.60, and was dropped. Such a side, fully scored and clean, now joins
  the matches at the end of the scan when a match at 0.50 or under was taken within two
  minutes of it in the same clothes (torso colour within 20 ΔE; a selfie anchor has no torso
  read, so identity and time alone decide there). It is sent with the held-back matches, with
  its real distance, so nothing on screen moves during the scan; the report's trail marks it
  `matched` with `rescuedBy` and the summary counts `sessionRescued`. Photos with other people,
  not head to toe, blurred, loose or otherwise gated never qualify. Verified on a staged
  selfie + profile pair: the side went from no match to Tier B, usable. Controller update:
  yes, `GallerySettings.swift`, `FaceVision.swift`, `LibraryScan.swift`.
- **Controller (iOS, Android and web hosts): the loose-garment legs check is skipped on a
  profile** (`looseGarmentSkipsProfiles`). Seen side-on the legs stack, so the leg outline
  reads wide for the joints even in fitted trousers and a profile in trousers was dropped as
  "loose garment: legs fit 0.40". The torso check, read by depth on a profile, and the garment
  labels still apply. On the 237 labelled photos no verdict changes. Controller update: yes,
  `GallerySettings.swift`, `BodyScore.swift`.

## [1.3.21] — 2026-12-01

**Page and controller.** The controller update replaces `GallerySettings.swift`,
`GalleryPhotos.swift`, `BodyScore.swift`, `FaceVision.swift` and
`LibraryScan.swift` (and the Kotlin files of the same names); the page works with
the 1.3.20 controller too, without the two new reads.

### Changed

- **Controller (iOS, Android and web hosts): a side cut at the knee is allowed**
  (`kneeLengthSidesEnabled`, `kneeLengthKnees` 2, `kneeLengthHeightShare` 0.73). A
  photo with the head and both knees in frame, no ankle, and the shoulders turned to a
  side now passes the head-to-toe gate as a knee-length side, scored with the shin
  reading missing and its height estimated from the knee, and sent with `kneeUp: true`.
  The page already ranks a `kneeUp` photo after every head-to-toe one and picks it only
  when no head-to-toe side is left for the slot. Fronts and three-quarters still need
  the ankle. Controller update: yes, `GallerySettings.swift`, `GalleryPhotos.swift`,
  `BodyScore.swift`, `FaceVision.swift`, `LibraryScan.swift` (and the Kotlin files of
  the same names).
- **Controller (iOS sample): a true profile reads its torso from the body's depth**
  (`profileTorsoReadEnabled`, `profileShoulderSpread` 0.20, `profileTorsoDepth`
  0.46, `profileTorsoDepthMax` 0.90). A 90° side photo has its shoulders on one
  spot and the near arm over the torso, so the torso rows stopped at the arm,
  read nothing, and the photo got no tier (`torsoUnreadNoTier`) and could never be
  picked. Now the rows run through the whole silhouette and the depth is read
  against a fitted body's, on the usual torso curve; the arms, which lie over the
  torso, take its fit. On the ten labelled sets this changes five verdicts, all
  toward the backend's: two fitted profiles become Tier A, two loose ones are
  dropped as loose garment and one more falls to Tier B. Controller update: yes,
  `BodyScore.swift` and `GallerySettings.swift`; mirrored to the Android sample
  (`BodyScore.kt`, `GallerySettings.kt`) and to the browser host's `bodyScore.ts`
  on the `web/gallerypick` branch.
- **Page: a true side before a three-quarter for the side slots** (switch
  `PRESELECT_TRUE_SIDE_FIRST`). The pre-selection now fills a side slot with a true
  side whenever one is available, and applies the different-session rule among the
  true sides; a three-quarter is chosen only when no true side is left. Before, the
  session rule could hand the second slot to a three-quarter from another day while a
  Tier A true side from the first pick's session stayed in the grid, and the locked
  picks then kept the shopper from swapping it in. Controller update: no.

## [1.3.20] — 2026-11-25

**Page and controller.** The controller update replaces `SwanEnvironment.swift`,
`ScanReport.swift` and `BodyScore.swift` (and the Kotlin files of the same names).

### Changed

- **Controller (iOS and Android samples): production builds now post the scan
  report too.** Both environments post to the one ingest; the report's
  User-Agent product token gains the environment as its last segment,
  `photoApp/ios/<build>/<env>` and `photoApp/android/<build>/<env>` (`sandbox`
  or `production`), and the telemetry page lists it as `Env` and filters by it
  (`?env=`). Reports from earlier builds count as sandbox. The ingest key now
  ships in production builds as well; return nil (iOS) or null (Android) from
  `SwanEnvironment` to turn reports off for a build. Controller update: yes,
  `SwanEnvironment.swift` and `ScanReport.swift` (and `.kt`).

### Fixed

- **Body score: a body could be blown up many times over.** The fixed-scale
  reading enlarges the photo until the torso is 400 px, with no upper limit, so
  a person tiny in the frame or a pose read with its joints bunched made one
  photo 49 MP (about 390 MB at once on a Samsung) and risked an out-of-memory
  crash. The enlarged photo is now capped at 24 MP (`fixedScaleMaxMegapixels` in
  `BodyScore.swift` and `BodyScore.kt`); on 1,021 labelled photos no score, tier
  or verdict changes. Android also copies only the body area into memory
  (`fixedScaleBodyOnly`), with the same readings on 381 bodies.

- **Page: the top-up camera looked zoomed on Android.** The photo screens ask
  the camera for upright 3:4 (1440×1920); Android reads the two sides the other
  way round and answers with a landscape 1920×1440 stream, which the portrait
  preview then crops to its middle, and the shot came out landscape. When the
  stream comes back landscape the page now asks again with the sides swapped,
  which gives the upright stream. Behind `CAMERA_PORTRAIT_RETRY`. The selfie
  screen (square) and iOS were unaffected. Controller update: no.

## [1.3.19] — 2026-11-20

**Page and controller.** The controller update replaces `LibraryScan.swift`,
`FaceVision.swift`, `BodyScore.swift`, `GallerySettings.swift`,
`ScanReport.swift` and `ViewController.swift` in `native-samples/`.

### Added

- **A camera shot must be the shopper.** The controller compares the face in
  a top-up photo with the selfie at the scan's match cut and refuses a stranger
  as unusable, with the notice "not the person in the selfie". Behind
  `captureIdentityCheck` in `GallerySettings.swift`; the Android sample does
  the same.

- **Page: knows which platform hosts it.** `config.platform` (`"ios"` or
  `"android"`) names the host; without it the page reads the bridge the host
  exposed (`webkit.messageHandlers.swanBridge` is iOS, `window.swanBridge` is
  Android), then the user agent, and assumes iOS. The result is logged once as
  `[swan/gallery] platform android (config)`. An existing iOS host needs no
  change.
- **Page: the platform goes to the Muse and to analytics.** The build request's
  `requestSource` is the detected platform (`android` on an Android host; it was
  always `ios`), and every gallery event carries a `platform` field.
- **Page: Android permission guides.** Behind `PLATFORM_GUIDES`. On an Android
  host the photo-access and camera-blocked pages use Android's words and
  Settings path ("Open Settings › Apps › {appName} › Permissions", "Photos and
  videos", "Allow all"), draw the Android permission screens, and show both
  "Open Settings" and "Try again", since Android does not restart the app
  after a permission change. Overridable per page through
  `content.galleryPick.libraryBlockedPage` / `cameraBlockedPage`
  (GALLERY_PICK_TEXT_CONFIG.md). iOS pages are unchanged.
- **Page: `config.photoScheme`.** The URL scheme the host serves thumbnails on
  (`<scheme>://thumb?id=…`), for a host that cannot register `swan-photo`.
  Defaults to `swan-photo`; iOS hosts send nothing.

### Changed

- **Mobile:** the options row (selfie, front, side bars) shows from the moment
  the scan starts, with empty bars, not from the first match. A shopper whose
  first match takes a while, as with an all-iCloud library, sees the same screen
  as everyone else.

- **Controller (sample):** the body score reads the person mask and the outline
  with the body at a fixed scale (torso 400 px) and the outline contrast over an
  8 px band, so the same photo scores the same whatever size it was rendered at.
  On 1021 labelled photos the outline readings that moved with render size fall
  from 106 to 34 (torso) and 123 to 67 (arms); 22 photos change tier, 10 of them
  up from B to A. Behind `fixedScaleEnabled` and `outlineBand` in `BodyScore`.
  Controller update: yes, `BodyScore.swift` (and `BodyScore.kt` on Android).
- **Controller (Android sample):** two parity fixes to the face-size floor and
  the "busy top" reading. A rotated photo's stored size is swapped to upright
  (most iPhone portraits are stored landscape), so a face no longer reads a
  third bigger than on iOS; and the busy reading shrinks the torso crop with a
  box average, as iOS does, so it sits within 0.01 of iOS; its line is 0.12
  (was 0.13), iOS's 0.11 plus the margin ML Kit's larger crop adds. Debug builds also log each face's landmarker width beside the
  box width (`debugFaceWidths`). Controller update: yes, `GalleryPhotos.kt`,
  `Labels.kt`, `GallerySettings.kt`, `FaceVision.kt`, `GalleryScan.kt`.
- **Mobile:** the picker shows from the moment the scan starts, with its skeleton
  grid and progress line, instead of a separate searching screen until the first
  match (`SCAN_GRID_FROM_START`). A library that is all in iCloud now looks like
  a local one while its downloads come in.
- **Mobile:** with no Tier A front or side left for a slot, the picker pre-selects
  the best usable Tier B one instead of leaving the slot empty; it is locked like
  any pre-selected body (`PRESELECT_BODY_B_FALLBACK`). The pre-select floor
  follows the controller's Tier A line, now 0.60. Controller update: yes, the
  sample's `fullLengthTierALine` is 0.60.

- **More full-length photos are pre-selected.** Tier A for a front or side
  starts at 0.55 (was 0.70) and the page's pre-select floor follows. Head to
  toe now needs the head, one knee and one ankle in frame; the body-height and
  foot-room checks are off behind `headToAnkleOnly`, an ankle counts for that
  check at confidence 0.15 (`gateAnkleConfidence`), and `gateKnees` sets the
  knees needed. A photo of the shopper sitting gets no tier (`sittingNoTier`),
  so it stays in the grid but is never pre-selected. The legs loose line is 0.50
  (was 0.35), so a coat hem spreading over the thighs reads as loose: on the
  labelled sets that drops 13 photos, 8 loose on the backend, 4 of them coats,
  and 5 fitted. Dark trousers in a dim room cost
  less (the body score's light lines are halved). On the 237-photo val set this
  lifts pre-selects from 32 to 77 and head-to-toe from 115 to 221; the backend
  accepts 226. Same on Android.

- **A jacket counts as loose clothing.** `jacket` joins the loose-garment
  labels at the same 0.3 line, so a coat or outer layer the classifier names
  is left out of the scan like a gown. On 784 labelled photos checked against
  the backend's own garment reading, this took agreement from 58% to 69%: 70
  coats now go, 4 fitted tops are lost. Dresses and coats the classifier does
  not name still pass; the backend remains the second gate for those.
  Android reads `jacket` higher (0.29–0.46 on T-shirts), so it uses its own
  line of 0.75 (`looseGarmentLineByLabel`), untested against the set.
- **Pre-selected fronts and sides are all locked, and only Tier A is picked.**
  A Tier B front or side (score 0.45 to 0.70) used to fill a slot Tier A could
  not, and could then be unticked, which made it vanish from the grid. Now a
  slot with no Tier A photo stays empty and the camera asks for that shot,
  and every pre-selected front and side stays selected, with the same short
  notice on tap. A camera shot can still be unticked, and now stays in the
  grid when it is, so it can be ticked again. A tapped photo the phone then
  refuses, or puts back down because its slot is already full, also stays,
  greyed out, instead of leaving the grid. Switches:
  `PRESELECT_FULL_LENGTH_FLOOR` (0.70) and `LOCK_PRESELECTED_BODY_TIER_A_ONLY`
  (off).
- **Selfies without camera data are allowed again.** `noCameraDataGateEnabled`
  is off in the controller. A selfie saved from an app or sent through chat has
  no make, model or focal length; since 1.3.7 it was dropped as `no camera
  data`, now it is judged like any other, with its distance read as a phone's
  front camera (30 mm equivalent), as before 1.3.7. A shopper's selfies often
  arrive that way. The gate stays as a switch.
- **Page: no "Your photos haven't been uploaded" under a failed build.** By
  then every photo is uploaded, so the failed screen shows the note only when
  an upload stalled. The note's text key is unchanged.
- **Loose clothing is left out.** Behind `looseGarmentGateEnabled`. A front
  or side photo in an outfit that hides the body is dropped from the scan, as
  a covered face already is: either the classifier names a gown, sari, kimono,
  wedding dress, cloak, poncho, bathrobe or costume at 0.3 or more, or the
  torso or legs read far wider than their joints (fit 0.35 or under, with
  nothing covering the region, and legs only when standing with legs apart).
  Counted as `loose garment` in the summary's `unusableGates` and the scan
  report's trail. Replayed on 612 saved body photos: 32 would go, none Tier A.
- **An animal beside the shopper is left out.** Behind `animalBesideDrops`
  (controller). A dog, cat, horse or other animal the object detector names at
  0.5 or more, at least a quarter of the shopper's height, is read like a second
  person: the photo never reaches the grid, counted as `animals` in the scan
  summary and `animal` in the report's trail. Decided by the photo alone, so the
  scan store keeps it (rules version 13).
- **A photo whose torso could not be read is never pre-selected.** Behind
  `torsoUnreadNoTier` (controller). A front or side whose torso width the
  outline walk could not measure gets no tier: it stays in the grid for a hand
  pick, but the picker never fills a slot with it. Replayed on 633 saved body
  photos: 80 lose their tier, all Tier B or lower, none ever pre-selected.
- **Camera photos go through the scan's gates.** Behind `captureGatesEnabled`
  (controller). A photo taken with the flow's own camera is scored like a
  scanned one: the selfie gates (looking down, head turned, eyes closed, too
  dark, …), the body score and the loose-garment gate. A gated photo is answered
  with `error: "unusable"` and `scoreFilter` naming the gate, and the page shows
  "That one won't work — looking down. Try again." instead of selecting it.
  Before, a camera selfie skipped every quality check.
- **Page: "Take it now" takes several photos per visit.** Behind
  `TOPUP_MULTI_SHOT`. The camera stays open after a shot. When the phone
  answers, a good shot fills its marker in the row above the preview
  ("Side 1/2" → "2/2") and the heading moves to the next missing angle; a
  wrong angle or an unusable shot shows the usual notice and the marker stays.
  With every angle covered the page returns to the picker by itself, every
  shot in the grid and the good ones selected; Back does the same once a shot
  was taken, waiting for a shot still being checked. The button reads "Take
  photo". Camera shots are never locked, so the shopper can swap among them. New text keys in `topUpPage`
  (see GALLERY_PICK_TEXT_CONFIG.md); event `topup_done`. No controller change.
- **Page: a Tier B front or side can be unticked.** Behind
  `LOCK_PRESELECTED_BODY_TIER_A_ONLY`. The lock on pre-selected body photos
  now holds Tier A picks only; a Tier B pick (the best of a weak set, score
  under 0.70) can be dropped so the shopper can take one with the camera.

- **The progress bar counts iCloud downloads.** Each download queued during
  the local pass adds one to `total`, and each one settled (landed, rejected
  or given up at the deadline) adds one to `done`, so the bar reaches 100%
  only when the last photo is in. Before, it hit 100% at the end of the local
  pass and sat there through the iCloud pass while the picker stayed locked.
- **Scan report: a per-photo trail.** Test builds only (needs `ScanReport.url`;
  inert in production). Every photo the scan looked at gets an entry with its
  outcome, the readings behind it (face distance against the cut, body joints,
  shoulder spread and the type it gave, iCloud decisions), why it was withdrawn,
  and its filename in Photos, so a photo the shopper expected can be looked up
  and explained. The page never sees it.
- **`capture_shot_taken` and `topup_captured` say which camera.** A new
  `camera` field, `front` or `rear`, like `camera_capture` already has.
- **Page: the no-match camera follows the picker's order.** The five shots
  are now taken in the order the marker row shows: the selfie, then the two
  fronts, then the two sides. Before, the selfie came last.

### Fixed

- **Mobile:** the progress bar no longer sits full under "Still looking…" at the
  end of a scan. Once every photo is counted (`205 of 205`) and the host is still
  running its end-of-scan checks, the line reads "Checking the photos found…"
  and the bar sweeps until scan complete (`SCAN_FINISHING_LINE`). New text key
  `pickerPage.scanningFinishingText`. Controller update: no.
- **Mobile:** right after the camera, before the first photo is counted, the
  progress line reads "Preparing your photo library…" instead of "Still looking
  for more photos of you…" with no count. New text key
  `pickerPage.scanningPreparingText`. Controller update: no.

- **Mobile:** the photo top-up camera asks for an upright 3:4 frame by width and
  height (1440 by 1920), not by height alone: a square crops the head and feet,
  and Android returned a square when only the height was asked. The selfie
  camera stays square. <!-- reconstructed from the useCameraStream.ts diff on 20 Nov; check wording -->
- **The grid no longer goes blank while the scan runs.** Fronts and sides stay
  hidden until they are picked, so a scan whose first matches were bodies
  showed a white grid over the progress line. The grid now draws skeleton
  tiles until the first visible photo arrives (`SCAN_EMPTY_GRID_SKELETON`).

- **A camera selfie no longer sits in a padded tile.** The selfie stream is
  square and grid tiles are 3:4, so a camera selfie showed grey bands above and
  below. Camera-shot tiles now fill the tile (`is-capture`, display only); the
  photo sent to the Muse is unchanged, and library photos still show whole.
- **The loose-garment gate ignores the pose.** The torso rule now fires only
  when the shopper stands upright with the arms clear of the chest: not sitting,
  lying, leaning over 12°, arms crossed, or a wrist or elbow across the torso.
  The legs rule gets the same guard at the 25° lean line, so a slightly tilted
  person in a full skirt is still caught. Bending over a drawer, crouching,
  sitting on a sofa or posing with raised arms used to read as a loose outfit;
  on a labelled set of 784 photos, loose went from 103 to 34, and every photo
  that stopped being loose was a pose, not clothing. `scoreInputs` gains
  `torsoUpright`. No threshold changed.
- **The search screen's count is visible on a phone.** "Looking through your
  photos… 128 of 521" and its bar sat under nine placeholder tiles, below the
  fold on most phones. They are pinned in the footer now, where the picker
  shows the same count, so the two screens agree.
- **No countdown for the selfie on the no-match camera.** The screen shown
  when the scan finds nothing counted down by camera alone, so the selfie at
  the end of the sequence got the 6 s timer meant for full-length shots. It now
  follows the top-up rule: front and side count down on the front camera,
  a selfie and any rear-camera shot are taken at once.

---

## [1.3.18] — 2026-11-05

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended.** The update replaces the controller files in `native-samples/`:
it sends the app's name as `config.appName`, and selfies looking down are
ruled out from 5°. Older controllers keep working with this page; the
permission guides then say "this app".

### Changed

- **Camera-off and photo-access-off screens are step guides.** Behind
  `PERMISSION_GUIDES`. Refusing photo access, or a camera that will not open,
  now shows a full screen: a heading, numbered steps ("Search for {appName} in
  Settings", "Tap Photos", "Choose Full Access" / "Turn on Camera") with a drawn
  copy of the iOS Settings page, one *Open Settings* button and a privacy line.
  The camera guide replaces the camera screen on the selfie, photo and top-up
  steps; a busy camera shows *Try again* instead of Settings. *Try again* is
  otherwise gone: iOS restarts the app after a permission change. New text keys
  in `libraryBlockedPage` and `cameraBlockedPage` (see
  GALLERY_PICK_TEXT_CONFIG.md); the old keys are kept for the older screens.
- **`config.appName` is used.** It fills `{appName}` in every text and is drawn
  into the Settings mock. The sample controller sends the bundle's display name.
- **Sample: the session call is logged in Debug builds.** `SwanSession.swift`
  prints one console line per token request (address, HTTP status, the
  server's message; never the body or the key), so a refused key is visible
  at once. The sample's own code, not the page.
- **Selfies looking down are ruled out from 5°.** Behind
  `lookingDownConfirmed`: the eyes 5° or more below their resting point,
  with MediaPipe also reading them looking down (`gazeDown` 0.35 or more), is
  "looking down", as 9° or more already was. Looking down drops the upper
  lids over the iris, so the Muse gets the wrong eye shape. On two
  libraries the selfies judged looking down read 5.2° to 7.7° with
  `gazeDown` 0.38 to 0.63, and everyday selfies up to 4.3°. The second
  reading spares eyes held wide, which read low by angle alone (7.8° and
  5.4°) but 0.31 and 0.25 on `gazeDown`. Replayed on every saved scan, 94
  selfies: the four judged looking down are removed, nothing else.

---

## [1.3.17] — 2026-11-05

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended.** The update replaces the controller files in `native-samples/`:
the screen stays on during upload and build, and the new `GALLERY_TOKEN_EXPIRED`
message is answered. Older controllers keep working with this page; without the
update the screen can sleep mid-build and a refused token is not renewed.

### Changed

- **The screen stays on while photos upload and the Muse builds.** The
  controller disables the idle timer from `onUploadStart` to `onMuseEnd`,
  `onComplete` or `onError`, and on `GALLERY_RESET`, when the app leaves the
  foreground, and when the page's process is lost.
- **Page: the build wait survives a dropped socket and a backgrounded app.**
  When the socket ends without a verdict (timeout, dropped, could not open,
  or the app came back to the foreground), the page asks `/user/profile`:
  `isMuseGenerated` `success` finishes, `failed` fails, `in-progress` reopens
  the socket and keeps waiting, for up to 20 minutes from the moment the
  server accepted the build. Before, only a timeout checked the profile and a
  dropped socket failed at once. Behind `BUILD_RETRY_ON_DROP`,
  `BUILD_RECHECK_ON_FOREGROUND` and `BUILD_WAIT_BUDGET_MS`. Events:
  `muse_socket_retry`, `build_background`, `build_foreground`,
  `build_wait_exhausted`, `muse_profile_failed`.
- **Page: a refused token during the build wait is renewed once.** On a 401
  from `/user/profile` or `/muse/images` the page sends the host
  `GALLERY_TOKEN_EXPIRED`, waits up to 15 s for a new token to arrive in
  `RENDER_COMPONENT`, and retries the call once. Behind `TOKEN_RENEW_ON_401`.
  Events: `token_expired`, `token_renew_requested`, `token_renewed`,
  `token_renew_failed`. What the host does to get that token is its own:
  see the sample-app note below.
- **Page: a build accepted before a reload is resumed.** The page remembers
  the accepted `museId` (and the photo ids, to show them again) for its
  session and, after a reload inside the running app within 30 minutes,
  lands on "Creating your Muse" and checks the profile instead of starting
  from the intro. Closing the app forgets it; nothing is kept on the device. `onComplete` then carries `resumed: true` with
  empty ids. If that build then fails, the failure screen says the flow
  restarts (new text keys `failedPage.resumedSubHeadingTitle` and
  `resumedButtonText`) and `onRetry` carries `resumed: true`. Behind
  `RESUME_PENDING_BUILD`. Events: `build_resumed`, `build_resume_set_aside`.

### Sample app

Session handling is the sample's own; a shipped app mints tokens on its server
and does the same there.

- **A session is renewed before it can run out mid-build.** A token lives an
  hour. The sample mints a new session when the page (re)loads with under 50
  minutes left on the token (`SwanSessionConfig.renewMargin`), and on
  `GALLERY_TOKEN_EXPIRED`, answering with `RENDER_COMPONENT`.

---

## [1.3.16] — 2026-11-04

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended** for the two new socket callbacks in `handleCallback`; older
controllers work unchanged.

### Changed

- **Bridge callback events are named after the callback.** The PostHog event for a
  callback sent to the host is now `<shopDomain>/bridge/<callbackName>` (e.g.
  `hm_ie/bridge/onMuseEnd`) instead of `<shopDomain>/bridge/callback_sent`; the
  properties are unchanged. Update any PostHog filter on `callback_sent`.
- **A socket timeout checks the user's profile before failing.** After 10
  minutes with no final answer, the page calls `GET /user/profile` with the
  token. If `isMuseGenerated` is `"success"` and its `museId` is this build's,
  the flow goes on to the Muse images (`onMuseEnd` reports `ready`, with
  `data.via: "profile"`); otherwise the timeout error shows as before. A
  dropped or early-closed socket is unchanged. Events: `api_profile`, then
  `muse_profile_check` and `muse_profile_ready`, `muse_profile_not_ready` or
  `muse_profile_check_failed`.
- **The build socket reports its own open, close and error.** Two new
  callbacks, `onMuseSocketOpen` and `onMuseSocketClose` (with the close `code`,
  `reason`, `wasClean`, and `early` when it closed before the build settled),
  and three PostHog events, `<shopDomain>/gallery/muse_socket_open`,
  `muse_socket_close` and `muse_socket_error`. For those moments they replace
  the `api_socket` records; requests, frames and the build's outcome stay on
  `api_socket`. `onMuseEnd` and `onError` are unchanged. The controller's
  `handleCallback` lists the two new cases.
- **the building screen's strip no longer flashes.** On the phone the
  strip flashed once every loop (a blank frame at the restart) and again
  every ~10 seconds as it slid, the second too brief for a screen recording.
  Both came from how iPhone WebKit draws a wide moving layer: a soft-edge
  mask over it, and repainting it in 512 px tiles as it moves. The edges are
  now two fixed overlays, and each photo draws on its own layer, so the
  moving strip has nothing to repaint. Same look; the Reduce Motion fade is
  unchanged.
- **the per-photo events say where the photo came from.**
  `photo_selected`, `photo_deselected`, `photo_analysed`, `photo_rejected`
  and `photo_not_original` gain `source`: `camera` for a photo taken in the
  flow, `library` for one from the library. A camera photo never has an
  original and is uploaded as its JPEG, so `photo_not_original` with
  `camera` is expected; with `library` it is worth looking into.
- **every gallery event carries `purpose`**, one line saying what the
  event is for, from a table in `galleryAnalytics.ts`. A reader of the raw
  events needs no key.
- **one event per Live Photo video.** `paired_video_uploaded` with
  `assetId`, `uploaded`, `bytes` and `ms`, beside the run's
  `paired_videos_uploaded` count.

---

## [1.3.15] — 2026-11-04

**Mobile iOS only.** The npm package is unchanged. **Controller: no update
needed.** Page change only.

### Changed

- **With Reduce Motion on, the building screen fades between the photos.**
  The sliding strip is switched off when the phone asks for reduced motion,
  so the screen stood still for the whole build and read as frozen. It now
  shows one chosen photo at a time, fading to the next every 3.5 seconds;
  without Reduce Motion it slides as before, and the failure screen still
  stands still. Behind `BUILDING_FADE_WHEN_REDUCED_MOTION`.

---

## [1.3.14] — 2026-11-03

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended** for sandbox builds that post scan reports; older controllers
work unchanged.

### Added

- **A stored scan report is linked to the user in PostHog.** When Swan's scan
  ingest stores a sandbox build's report, the controller sends the page
  `onGalleryScanReportStored { id, photos }`, and the gallery records the
  PostHog event `<shopDomain>/gallery/scan_report_stored` with the user's email,
  its run id, the `scanReportId` and the photo count. The report itself still
  carries no email. No callback reaches the host. Older pages ignore
  the message.

---

## [1.3.13] — 2026-11-03

**Mobile iOS only.** The npm package is unchanged. **Controller: no update
needed.** Page change only.

### Changed

- **With no Tier A selfie, the best Tier B one is pre-selected.** Behind
  `PRESELECT_SELFIE_B_FLOOR` (0.60): the best Tier B selfie at that score or
  more, with the eyes at least 90 px apart, fills the selfie slot instead of
  leaving it empty. It can still be swapped. A library whose best selfie
  scored 0.673 (phone a little low, light from one side) had left the slot
  empty; it now gets that selfie, the one the user had picked by hand.
  Replayed on the 19 saved scans: the other 18 have Tier A selfies and pick
  as before.

---

## [1.3.12] — 2026-11-03

**Mobile iOS only.** The npm package is unchanged. **Controller: no update
needed.** Page change only.

### Changed

- **The picker shows selfies and the picked fronts and sides only.** Every
  selfie is in the grid; a front or side only while it is selected: the
  scan's pre-selection, made when the scan ends, and photos taken with the
  camera. Until the scan ends the grid holds selfies only. A front or side
  the scan could not find is taken with the camera. Photos with no type yet
  (older controllers) are still shown. Behind `SHOW_ONLY_SELFIES_AND_PICKS`.

---

## [1.3.11] — 2026-11-03

**Mobile iOS only.** The npm package is unchanged. **Controller: no update
needed.** Page changes only.

### Changed

- **Only a missing type can be picked.** With a selfie put down, only
  selfies stay tappable in the picker; the same for front and side. Before,
  any photo could fill the gap, so a third front could replace a side. A
  photo whose type an older controller sends only after the tap is put back
  down with "You already have enough {type} photos." when that type is full,
  and analytics records `photo_type_full`. The camera top-up and the
  pre-selection are unchanged. Behind `PICK_ONLY_MISSING_TYPE`.
- **The grid tiles no longer show the score, the photo id or the ⓘ.**
  `SHOW_SCORE_BADGE`, `SHOW_ID_BADGE` and `SHOW_SCORE_DETAILS` in
  `galleryConstants.ts` are now false; the code stays, and setting them back
  to true brings the review view back.

---

## [1.3.10] — 2026-11-02

**Mobile iOS only.** **Controller: update recommended.** The update replaces
`ViewController.swift`, `FaceExpression.swift` and `FaceCover.swift`. Older
controllers keep working with this page.

### Changed

- **A rescored selfie replaces its first values.** A selfie sent a second
  time with `rescored: true` (scored again from the shopper's own gaze
  resting point, see 1.3.9) now replaces the first values in the grid, the
  score sheet and the pre-selection. The 1.3.9 page kept the first ones.
- **"Blurred against usual" compares close selfies only.** Only selfies with
  the camera within 60 cm (`relativeBlurMaxCm`) take part: a face from a
  metre or more away holds less fine detail however sharp it is. On a phone
  scan, sharp photos from 1 to 3 m read 0.06× to 0.23× of the usual and
  were withdrawn. Those keep the absolute blur filter. The shaken selfie is
  still withdrawn.

### Added

- **`summary.blurBaseline`**, the shopper's usual fine detail the blur gate
  compared with.
- **The test scan report gains `droppedPhotos`** (`scanReportURL`, off in
  the shared sample): each withdrawn match with its readings, why it went
  and its reading against the line.

---

## [1.3.9] — 2026-11-02

**Mobile iOS only.** **Controller: update recommended.** The selfie ranking
changes in the controller, and the page gains a score sheet for review. The
update replaces `ViewController.swift`, `FaceExpression.swift` and
`ScanStore.swift`. The results store's rules version is 12, so the first scan
after the update is a full one. Without the controller update the sheet still
opens, with the parts and readings but without the signals, reasons and order
pieces.

### Changed

- **The selfie head tilt comes from MediaPipe.** Behind
  `mediaPipePitchEnabled` in the controller, on. The 15° head-tilt gate and
  the pose group of the selfie score read the pitch from the MediaPipe face
  model already in the app, instead of Vision's. On three libraries Vision
  read 8° to 14° on selfies that were level by eye (one read 9.0° where
  MediaPipe read 3.6°), and Vision has no sign, so a camera above and below
  the face read alike. Measured effect on the test libraries: selfies that
  Vision over-read moved up, several from Tier B to Tier A, and two that
  Vision had gated as pitched came back in at Tier B.
- **A camera below the face costs the selfie.** Behind `cameraBelowSlope`
  (0° to 6°) and `cameraBelowCap` (0.6). When MediaPipe reads the camera
  looking up at the face, the pose group loses a little for each degree: 0.83
  at +1°, 0.67 at +2°, and 0.6 from +2.4° up, never lower. A slope rather than
  a line, so a reading that moves by a tenth of a degree between two scans
  moves the score a little, not by 14 percent. Measured on a labelled set:
  eye level read −1.6°, above −3.8° and −7.3°, below with the head fairly
  level +2.3° and +14.2°, below with the eyes looking down at the phone
  +1.2°. `scoreInputs` reports the angles to two decimals. A head tipped down
  toward a low phone reads level or above and is not caught.
- **Gaze is scored.** Behind `gazeCurve` (4° to 12°) and `gazeRest` in the
  controller. The gaze group was 1 for every selfie; it now reads how far
  the eyes point from where they sit when looking at the screen. Set on a
  labelled set of 14 selfies: the screen and the lens read 2° apart (both
  full marks), small looks to a side, up or down 1° to 6°, looks far to a
  side 16° to 21° (zero). A selfie with gaze 0 scores 0, like any group at
  0. A head turned with the eyes back on the lens counts as looking at the
  lens (`gazeHeadShare`, 0.37 of the head's turn): four labelled selfies,
  head turned 28° to 37°, all read within 4°. The resting point is the
  shopper's own (`gazeRestFromSelfie`): where the eyes sat in the selfie
  taken at the start of the flow, looking at their own screen on their own
  phone, so eye shape and the lens-to-screen gap of each phone are allowed
  for. Within 6° of the default on each axis (`gazeRestMaxShift`), else the
  default 0° / −7.5°. `scoreInputs` gains `gazeRestYaw` and `gazeRestPitch`,
  the point each selfie was measured from. The resting point is the
  shopper's own (`gazeRestFromLibrary`): when the scan ends, the middle of
  the eye readings of their selfies (5 or more, within 6° of the default),
  and each selfie's gaze is measured again from it. The selfies whose score
  changed are sent again with `rescored: true` before the pre-selection, and
  the page takes the new values (from 1.3.10; the 1.3.9 page keeps the first
  ones). On a second tester's library the eyes rest
  2° lower and turned 1.5° to a side: 12 selfies scored again, four gaining
  2–3 percent, one moving from Tier B to Tier A; the pick did not change.
  The looking-away gates are decided during the scan, from the default.
  Taking the resting point from the start-of-flow selfie instead
  (`gazeRestFromSelfie`) is in the controller and off: that selfie is taken
  in the page's camera, where the eyes rest about 3° away from Camera-app
  selfies.
- **Selfies looking off the camera are ruled out.** Behind
  `lookingAwayGateEnabled`: eyes 12° or more off in any direction ("looking
  away"), 5° or more up ("looking up"), 9° or more down ("looking down"). The
  spec only scores gaze; a selfie with the eyes far off scored 0 and stayed
  in the grid. On the labelled library: everyday selfies within 1.4° up or
  down and 3° sideways; the far looks and side glances are ruled out.
- **Selfies shot from far below or above, and blurred selfies, are ruled
  out.** "Camera below" (`cameraBelowGate`): MediaPipe's pitch +8° or more;
  a selfie from a phone at the chest read +9.9°, everyday selfies on three
  libraries up to +6.8°. "Camera above" (`cameraAboveGate`): the head tipped
  back to a phone held high reads level, so the face's proportions (upper
  face over lower, 1.10 or more) with Vision's pitch (12° or more) decide;
  set on one example, everyday selfies up to 1.074. "Blurred against usual"
  (`relativeBlurGateEnabled`): when the scan ends, a selfie whose face holds
  under 45% of the shopper's usual fine detail is withdrawn through
  `dropped`; a shaken selfie read 0.39 of the same person's sharp ones,
  sharp selfies down to 0.51. `scoreInputs` gains `faceDetail`; `summary`
  gains `blurDropped`.
- **The selfie's roll comes from MediaPipe, with a gate at 30°.** Behind
  `mediaPipeRollEnabled` (pose curve 2° to 30°) and `rollGateEnabled`
  ("head tilted" at 30° or more: lying on a pillow, the head on a shoulder).
  Vision's roll over-read level heads: one selfie read 11° in Vision and 1°
  in MediaPipe, and its score rose from 0.74 to 0.82.
- **Clear glasses no longer count twice in visibility.** The segmenter reads
  the frames as covering part of the face, on top of the glasses cap; with
  glasses on, `glassesOvalAllowance` (0.08) of the oval is allowed for, so
  the cap (0.85) is what glasses cost.
- `scoreInputs` gains `lidGap` (eye openness: the gap between the lids over
  the iris's width, the narrower eye) and `skinSideRatio` (light evenness on
  the face's skin pixels, split on its midline), logged only, to be decided.
  `FaceCover.read` takes the face's landmarks for the second.
- **The selfie head-tilt gate is 12°**, was the spec's 15° (`gatePitchDegrees`).
  On the labelled library every selfie between 12° and 15° was a
  camera-below or dark-room shot, all Tier B.
- **The selfie taken at the start of the flow is checked like a library
  selfie.** Behind `selfieCheckMediaPipe` in the controller, on. Its head
  turn and tilt come from the MediaPipe face model instead of Vision's, which
  over-read level selfies by 8° to 14°, with the same 15° limits; and eyes
  12° or more off the screen (`selfieMaxGazeDegrees`, where the gaze score
  reaches zero) send it back. Both use the page's existing
  `selfie-not-frontal` message, "Look straight at the camera and try again",
  so the page is unchanged. Without a MediaPipe reading, Vision's angles as
  before.
- **A frown caps expression at 0.6**, was 0.5 (`frownCap`), the value on the
  client's test sheets. The other expression caps stay at 0.5 and an open
  smile at 0.4. It moves only selfies whose sole expression cap is a frown,
  by about 3 percent of the score.
- **Selfies with a hand near the face, a smaller wink, or a scarf or high
  collar are ruled out.** "Hand near face" (`handNearFaceDrops`): a hand with
  10 or more points anywhere in the padded face box grown 2.5 times
  (`handNearFaceScale`) — a V sign, a wave, a hand on the chin or raised
  above the head; the hand detector's crop widens from 1.8 to 3.5 face boxes
  (`handsNearCropScale`) to see it. Selfies only. On four test selfies with a
  hand all four went, twelve without stayed in. "One eye closed" also covers
  a smaller wink (`unevenBlinkDrops`): one eye 0.35 or more closed and 0.2
  more than the other (`unevenBlink`, `unevenBlinkGap`); both eyes half shut
  together stay in. On 3,956 public faces the eye drops rise from 3.0% to
  4.0%. "Scarf or high collar" (`scarfGateEnabled`): Vision's classifier calls
  the head crop a scarf at 0.3 or more (`scarfConfidence`); a fleece collar
  up over the jaw read 0.33–0.55, none of 31 test selfies reached it, hoodies
  among them, and the hoodie label stays logged only. `scoreFilter` gains
  `hand near face` and `scarf or high collar`; `scoreInputs` gains
  `handNearFace`.

### Added

- **A score sheet on each tile.** Behind `SHOW_SCORE_DETAILS` in
  `galleryConstants.ts`, on for review. Each scored tile shows an ⓘ in its
  bottom-right corner; a tap opens a sheet from the bottom with the photo's
  parts and weights, every signal behind each part with the one that set it
  marked, a short explanation of each part, the calculation of the score and
  of the grid order, and all the raw readings. The ⓘ works while the scan
  runs. Off, the tiles are as before.
- The controller sends, for the sheet: `scoreReasons` (what held each part
  under 1; on a front or side also the outfit multiplier), `scoreSignals` (on
  a selfie, every signal of each group with its 0–1 value and the working
  behind it, shown under each signal on the sheet) and `orderParts`
  (on a Tier A photo, `recency`, and on a selfie also `choices` and
  `personal`).
- `scoreInputs` on a selfie gains `mpPitch`, `mpYaw` and `mpRoll` (MediaPipe's
  head angle in degrees, pitch positive when the camera looks up at the
  face), `faceRatio` (nose to brow over nose to chin), `gazeUp`,
  `gazeDown`, `gazeSide`, and `eyeYaw`, `eyePitch` (where the eyes point in
  the head, in degrees, from the iris against the eye corners; yaw positive
  toward the image's right, pitch positive downward). The last six are
  logged only, for setting the gaze curve from labelled photos.
- `scoreInputs` on a selfie gains `iso` and `exposureMs`, the camera's ISO
  and shutter time from the photo's metadata, logged only. A dark-room
  selfie's face reads as bright as a lit one, because the phone brightens
  it; the ISO is what shows the low light.
- **Low light counts in the light group.** Behind `lowLightISO` in the
  controller: full marks up to ISO 1600, zero at 5000. On an iPhone 12
  everyday selfies read ISO 320–800 and the dark-room selfies 1600 to 4000;
  on an iPhone 13 Pro everyday indoor selfies read 1000–1250. ISO scales differ between camera sensors, so the line is to be
  checked on other phones.
- **Selfies at ISO 2500 and over are ruled out**, "too dark" (`tooDarkISO`).
  The dark-room selfies (ISO 3200, 4000) go; one a little dark (1600) stays
  in at a lower score.

---

## [1.3.8] — 2026-10-30

**Mobile iOS only.** **Controller: update required** for the new ranking. The
page pre-selects selfies by the `tier` the controller sends and sorts the grid
by its `order`; an older controller gets the 1.3.7 behaviour (ranking by
`score`), and an older page ignores the new fields. The update replaces
`ViewController.swift`, `FaceExpression.swift` and `ScanStore.swift`, and
adds `BodyScore.swift`, `BodyObjects.swift` and the model
`FaceModels/efficientdet_lite0.tflite` (4.6 MB, a member of the app target).
The results store's rules version is 11, so the first scan after the update
is a full one.

### Added

- **The v2 body score for fronts and sides (plan item 5).** Behind
  `fullLengthScoreV2` in the controller, on. A matched front, three-quarter
  or side is scored on the body, not the face: T = visibility^0.7 ×
  openness^0.2 × quality^0.1, with visibility = 0.4 torso + 0.4 legs + 0.2
  arms. Each region is read from Vision's person segmentation and the pose
  joints: how close the outline sits to the body (torso width over the
  shoulders and hips 1.05 to 1.35, thigh 0.45 to 0.70, shin 0.30 to 0.50
  and arm 0.25 to 0.45 of the torso length), the contrast at the outline,
  the light on the region and visible skin. Openness: sitting, leaning,
  lying, crossed arms or ankles and hidden hands lower it. Quality: the
  sharpness of the body. Tier A at 0.70 or more, Tier B down to 0.45
  (`fullLengthUsableFloor`), unusable below. Gates: a body under 400 px
  head to ankle, a blurred body, and objects over a quarter of the body.
  The face filters (sunglasses, hand, closed eyes, smile, exposure) no
  longer apply to these photos; the document gate does. A busy top
  multiplies T by 0.8 (`fullLengthOutfitMultiplier`), and the tier follows
  the final value. Messages: `score` is T, `tier` A or B, `usable` false
  below the floor or gated, `scoreParts` torso, legs, arms, openness,
  quality, and `scoreInputs` the readings behind them.

- **Garment caps (plan item 5b).** Behind `garmentCapsEnabled`, on. Vision's
  whole-photo labels, already read for every match, cap a region when a
  garment hides its shape (`garmentCaps`): a suit or tuxedo at 0.4 or more,
  or a lab coat (how a sherwani reads) at 0.3 or more, caps torso and arms
  at 0.2; a suit at 0.22 or more caps them at 0.5; a gown, sari, kimono or
  wedding dress at 0.3 caps the legs at 0.2; a hoodie at 0.5 caps the torso
  at 0.5; a jacket at 0.6 caps torso and arms at 0.5. Measured on test
  photos: a sherwani read lab coat 0.33 to 0.49 or suit about 0.5, a
  bandhgala suit 0.24 to 0.36, plain clothes suit 0.21 or less. With
  `fullLengthLabelLog` the console lists the labels over 0.2 per match.

- **Objects over the body (plan item 5b).** Behind `objectReadEnabled`, on.
  MediaPipe's EfficientDet-Lite0 object detector (`BodyObjects.swift`, in
  the MediaPipe pod already shipped) finds handbags, backpacks, suitcases,
  umbrellas, bicycles, motorcycles, chairs, benches and couches at 0.3
  confidence or more. The share of each region's outline inside the boxes
  lowers that region; 25 percent or more of the whole body
  (`objectBodyGate`) makes the photo unusable. A box covering 90 percent or
  more of the body (`objectAround`) is scenery around the person and is
  ignored, and a chair, bench or couch counts only when the person is
  sitting. About 25 to 30 ms per match on an iPhone.

- **Outfit colour for the session rule (plan item 5c).** Each front and
  side carries `outfit`: the CIELAB mean of the trunk and of the thighs.
  The page takes a second front or side from the same session as the first
  only when the outfit differs by a colour distance of 20 or more
  (`PRESELECT_SESSION_OUTFIT_DE`); the same outfit in one session measured
  under 10, different outfits 20 to 40.

- **Pre-selected fronts and sides stay selected.** Behind
  `LOCK_PRESELECTED_BODY` on the page, on. Tapping one shows a short notice
  (`lockedPickNotice`) instead of deselecting it; the selfie can still be
  swapped. The subtitle names what the scan found and what is still
  needed (`pickedSubHeadingTitle`, `pickedPartialSubHeadingTitle`).

- **Selfies first after the picks.** Behind `SELFIES_FIRST_AT_SCAN_END` on
  the page, on. When the scan ends the grid shows the pre-selected photos,
  then every other selfie, then the fronts and sides, each in its ranked
  order.

- **Documents gated (plan item 2c).** Behind `documentGateEnabled` in the
  controller, on. A photographed ID card, passport or page with the shopper's
  face on it is out (score 0, hidden) when Vision's classifier labels it
  document-like (the document, printed page, handwriting, receipt, ticket,
  screenshot and passport labels summed to 0.5 or more, or handwriting alone
  at 0.3 or more), or when those labels reach 0.3 and Vision's document
  detector finds a page under 90 percent of the frame with the face inside
  it (`documentPageLabelLimit`, `documentPageAreaLimit`). Any match type.
  `scoreFilter` gains `document`; `summary` gains `documentRead`,
  `documentLabelled`, `handwritten`, `faceOnPage`, `faceOnDocument` and
  `textHeavy`. Measured on three libraries: five IDs and passports caught
  (labels 0.40 to 1.73), clean photos read 0.16 or less, and the two photos
  the labels put at 0.37 with no page found were confirmed not to be
  documents and stay in.

- **The v2 selfie score (plan item 3).** Behind `selfieScoreV2` in the
  controller, on. A selfie that passed the gates scores T, 0 to 1: six
  groups, each the lowest of its signals, combined by a weighted geometric
  mean (pose 0.30, light 0.20, gaze 0.15, expression 0.15, visibility 0.10,
  detail 0.10), each signal a straight line from 1 at its tolerance to 0 at
  its limit. Pose: pitch 3° to 15°, yaw 5° to 20°, roll 5° to 20°, camera
  40 cm to 25 cm. Light: the brighter half of the face over the darker 1.3×
  to 2.0×, the face over the whole frame 0.8 to 0.4, blown-out face pixels
  1 to 5 percent, a colour cast. Expression: a closed smile, eyes held wide
  or brows raised (the eyes-wide reading from 0.05), pursed lips (0.6 or
  more) and a frown (0.25 or more) each cap the group at 0.5, an open smile
  at 0.4. Visibility: the face oval's visible share 95 to 85 percent,
  glasses cap it at 0.85. Detail: sharpness, and eye spacing 120 to 60 px in
  the original. Gaze and camera height score 1 until measured. T at 0.70 or
  more is Tier A, except a selfie whose eyes are under 90 px apart
  (`tierAEyeSpacingMin`), which is Tier B whatever its T. The 1.3.x parts,
  bands and multipliers no longer apply to selfies; fronts and sides have
  the body score below. `onGalleryMatchFound` gains `tier` (`A` or `B`)
  and `wideEyes`; for a selfie `scoreParts` is the six groups and
  `scorePenalties` is left out; `scoreInputs` gains `pucker`, `funnel`,
  `press` and `browDown` from the expression model. The page pre-selects a
  selfie from Tier A only (`PRESELECT_TIER_A_SELFIES_ONLY`), a wide-eyed
  one only when no other is left (`PRESELECT_WIDE_EYES_LAST`), and allows
  a repeat of a picked shot once no fresh Tier A selfie is left; a Tier B
  selfie stays in the grid for the user. Measured on three libraries (124,
  3,039 and 3,544 photos): 8 of 16, 13 of 22 and 6 of 7 selfies in Tier A;
  the pick was the top neutral Tier A selfie each time; the client's
  reported pursed-lip selfie is Tier B on the camera distance.

- **Ordering (plan item 4).** Behind `orderV2Enabled` in the controller, on.
  Each match carries `order`, which the page uses for the grid and the
  pre-selection in place of `score` (the badge keeps showing `score`). Tier
  A sends 1 + R, Tier B sends T, so Tier A photos come first and Tier B keep
  their order after them. For a selfie R = 0.45 T + 0.40 P + 0.15 recency,
  with recency 1 up to 12 months and 0 from 36, and P = 0.7 × 0.5 (no
  aesthetic score yet) + 0.3 × the person's own choices (a favourite 0.5,
  edited 0.25, their pick from a burst 0.25, capped at 1); for a front or
  side R = 0.8 T + 0.2 recency, with recency 1 up to 6 months and 0 from
  24. A front or side takes its tier from the body score. The match also
  carries `takenAt` (capture time, ms since 1970): the page takes the second
  front and the second side from a different session, at least an hour from
  the first (`PRESELECT_SESSION_GAP_MS`), or from the same session in a
  different outfit; only a usable photo at or over the floor
  (`PRESELECT_FULL_LENGTH_FLOOR`, 0.45) is chosen, and with none the slot
  stays short. `PRESELECT_SESSION_WEAK`, the face-based fallback for an
  older controller, is off.
  Measured on three libraries: the second front came from another session
  on each; a favourite moved a selfie up by 0.06 as the formula says.

- **Own photos kept through the gap rule.** Behind `ownPhotoKeepEnabled` in
  the controller, on. A match the gap rule or the weak-reference cut would
  withdraw stays when its face is under 0.48 (`ownPhotoKeepLimit`) from the
  nearest sure match, a shown match under 0.40 to the selfie
  (`ownPhotoCore`). Photos of one person sit closer to each other than to a
  quick selfie: on three libraries, with the owners naming each photo, own
  borderline photos sat 0.15 to 0.47 from their sure matches and other
  people 0.50 and over. `summary` gains `ownKept`. With
  `ownPhotoLogEnabled` the console shows each borderline face's nearest
  distance to the sure matches and the capture date of every photo the gap
  rule touches.

- **Review aids on the page.** Each tile shows the first 8 characters of its
  photo id (`SHOW_ID_BADGE`), the `id=` the controller prints on every MATCH
  line, next to the score badge (`SHOW_SCORE_BADGE`). Both are for the
  review build and off for a release to shoppers.

### Changed

- **Light counts blown-out pixels only** in the v2 selfie score. Counting
  black pixels too zeroed well-lit selfies with dark hair, a beard or a night
  background (6 to 15 percent "clipped" on two libraries).
  `scoreInputs.clipped` is unchanged.

- **Camera data is read from the original**, not the edited copy, so an
  edited selfie is not gated for missing metadata when the edit dropped it.
  This is what moved the results store to rules version 9.

---

## [1.3.7] — 2026-10-29

**Mobile iOS only.** **Controller: update recommended.** Older controllers
keep working with this page; without the update, photos are sorted by the
1.3.x rules (no three-quarter, no knee-up flag) and `scoreInputs` is left
out. The page must be on this release or later for a controller with the
new sort: an older page rejects the `three-quarter` type. The update adds
`FaceCover.swift` and a 16.4 MB model file to the target.

### Added

- **Photos sorted the v2 way (plan item 1).** Behind `typeSortV2` in the
  controller, on. A selfie is a face with no knee or ankle joint in frame
  and eye spacing of 60 px or more in the original (`selfieEyeSpacingPixels`,
  `selfieEyeFloorEnabled`); a knee-up photo is never a selfie, whatever the
  face size. A full-length photo turned 30° to 45° is a `three-quarter`
  (`threeQuarterDegrees`), which the page puts in a side slot; from 45° it is
  a `side` as before. `onGalleryMatchFound` and `onGalleryPhotoAnalysis`
  gain `kneeUp`, true for a head-to-knee photo, which the page pre-selects
  only when no head-to-toe photo is left for the slot; with the knee rule
  off (see Changed) the controller sends it as false. `summary` gains `matchedThreeQuarter` and
  `selfieSmallEyes`; the console MATCH line shows the eye spacing. The
  results store's rules version is 2, so the first scan after the update is
  a full one. Measured on two libraries (123 and 2,875 photos): no selfie
  under the eye floor, three-quarters at 32° to 44°, sides unchanged.

- **Selfie gates the v2 way (plan item 2, the part that needs no new
  model).** Behind `selfieGatesV2` in the controller, on. A photo sorted as a
  selfie is now out (score 0, hidden) where 1.3.x ranked it lower or let it
  through: head pitched over 15° or turned over 20°, mouth open, teeth
  showing on a face that is not smiling, a black or blown exposure, the face
  contour at the frame's edge, the camera under 25 cm
  (`tooCloseGateEnabled`), and no camera data in the original
  (`noCameraDataGateEnabled`). A smile showing teeth stays in and ranks low
  (`smileKeepsTeeth`), as before. The camera distance comes from the iris
  size the expression model already reports and the focal length in the
  original's metadata, read from the phone's copy of the file; a photo with
  no metadata is read as a phone's front camera (30 mm equivalent, counted
  as `focalAssumed`), and a camera photo without a 35 mm equivalent gets no
  distance. At the end of the scan a selfie whose more closed eye is under
  40 percent of the shopper's median openness is withdrawn through `dropped`
  (`relativeEyeGateEnabled`; on three libraries the fixed closed-eye gate
  caught every such face first). `onGalleryMatchFound.scoreInputs` gains
  `cameraCm`, `irisPx`, `eyeSpacingPx`, `focal35`, `focalAssumed` and
  `cameraData`; `scoreFilter` gains `head pitched`, `head turned`, `mouth
  open`, `teeth showing`, `exposure`, `too close` and `no camera data`.
  `summary` gains `unusableGates` (a count per filter), `eyeDropped`,
  `eyeBaseline`, `coverHints` (matched selfies the classifier labelled with
  a scarf, mask, hood, earmuffs, headphones or tiara; logged, not filtered)
  and `focalAssumed`. The results store's rules version is 4. Measured on
  three libraries (124, 124 and 2,944 photos): on the large one the new
  gates removed 12 turned heads, 6 pitched, 2 cut by the frame and 1 with no
  camera data from 87 matches, none for distance (clean selfies sat at 27 to
  45 cm), and the metadata read cost 0.7 s over 95 originals.

- **Covered faces gated (plan item 2, the rest).** Behind `coverGatesEnabled`
  in the controller, on. A photo sorted as a selfie is out when a cap or hat
  is on (Vision's hat labels at 0.5 or more; was a ×0.6 demotion), when
  clothes or an accessory cover 30 percent or more of the hairline band
  (`coverHairlineLimit`) or 40 percent or more of the jaw band
  (`coverJawLimit`), or when 15 percent or more of the face oval is neither
  skin nor hair (`coverFaceLimit`): a hood, a scarf, a mask, an object. The
  bands come from the MediaPipe multiclass selfie segmenter
  (`FaceModels/selfie_multiclass_256x256.tflite`, 16.4 MB, Apache 2.0, run
  by the new `FaceCover.swift`) on the head crop at 256 px. It reads only a
  selfie that no other gate has dropped (`coverReadEnabled`), about 170 ms a
  read. Eyeglasses are untouched: they read 0.03 to 0.06 on the face oval
  against 0.26 to 0.34 for sunglasses. `scoreFilter` gains `cap or hat`,
  `hairline covered`, `jaw covered` and `face covered`; `scoreInputs` gains
  `coverHairline`, `coverJaw` and `coverFace` when the segmenter read the
  photo; `summary` gains `coverRead` and `coverFacts` (how many read selfies
  sat over each limit). The results store's rules version is 6. Measured on
  three libraries: the 124-photo one lost its three capped selfies to the
  hat gate (two more had already gone for sunglasses) and nothing else; the
  2,944-photo one lost one hooded head (hairline 0.82, no hat label from
  Vision) and no selfie with eyeglasses; a bare jaw with the chin lowered
  onto a dark polo collar read 0.33, which put the jaw limit at 0.4. The
  read cost 2.5 s over 15 selfies on an iPhone 12.

- **The raw readings behind the score.** `onGalleryMatchFound` gains
  `scoreInputs`, what each part of `scoreParts` was worked out from: head
  `yaw`, `pitch`, `roll` (degrees), `faceWidth` (pixels), `quality`,
  `brightness`, `clipped`, `backlight`, `blur`, `smile`, `jawOpen`, `blink`,
  `browUp`, `squint`, `eyeWide`, `teeth`, `sunglasses`, `cap`, `handOnFace`
  (1 or 0), `dressy`, `busy`. Expression readings are left out when the
  expression reader did not run, light readings when the face could not be
  read.

- **Score details in `onImageSelect`.** The callback gains `type`, `distance`,
  `score`, `rank`, `scoreParts`, `scorePenalties`, `scoreFilter` and
  `scoreInputs`. Each is left out when the controller did not send it.

- **What is collected.** The score details of the photos a user selects are
  sent to Swan's analytics. No photo ids, no images.

### Changed

- **Head-to-knee photos are not shown.** Behind `kneeLengthEnabled` in the
  controller, off. Muses built from head-to-knee photos were not good
  enough, so only head to toe counts as full length and a head-to-knee photo
  is "not head to toe". `kneeUp` stays in the messages and is false; the
  page's knee-up handling is unchanged for a controller that turns the rule
  back on. On the 2,944-photo library 14 of 81 matches had come in on the
  knee rule.

### Fixed

- **iCloud downloads stopped at the end of the scan.** The downloads still
  queued when the iCloud pass reached its deadline, or when a new scan
  replaced the running one, used to carry on in the background and their
  results were thrown away. They are cancelled now; the few already in
  flight finish within their timeout. Seen on a 3,544-photo library on
  mobile data, where 22 downloads were left at the deadline.

---

## [1.3.6] — 2026-10-28

**Mobile iOS only.** The npm package is unchanged. **Controller: no update
needed.** Page fixes only.

```
https://swan-mobile-web-component.swan.so/v1.3.6/index.html
```

### Changed

- **A repeat of a good shot beats a weak photo in the pre-selection.** The
  picks still take one photo per shot (`dupGroup`), but when every photo of a
  new shot for a slot scores under 0.5, the best photo left fills it even if
  it repeats a shot already picked. A scan had picked a 0.09 side view over
  the 0.70 second frame of the side already picked. `PRESELECT_REPEAT_BELOW`
  in `galleryConstants.ts`.

### Fixed

- **The last matches of a scan were left unsorted and out of the
  pre-selection.** The controller streams the matches it held back for the
  gap rule one moment before the scan-complete message; the page ranked the
  grid and chose the picks from a copy of the scores that had not yet taken
  them in. Those photos sat at the bottom of the grid in arrival order, and a
  better side or front among them was never considered. Present since the
  ranking at scan end in 1.3.0.

---

## [1.3.5] — 2026-10-28

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended.** Older controllers keep working; without the update, a second
scan takes as long as the first, iCloud downloads on mobile data keep the 20 s
limit, and the score breakdown is left out.

```
https://swan-mobile-web-component.swan.so/v1.3.5/index.html
```

### Added

- **Scan results kept between scans.** The controller now remembers, on the
  phone, what it learned about each photo: a verdict that does not depend on
  the selfie (no face, a group, face too small, not head to toe, and so on)
  or, for a photo that could match somebody, the face vectors of its faces.
  The next scan for the same account counts the known photos without loading
  them and compares the new selfie with the stored vectors; only a possible
  match is loaded and goes through every rule as before, so the result is the
  same. An iCloud photo is downloaded once in its life, and after that only
  when it matches. On a 3,533-photo library with 741 photos in iCloud the
  second scan took 76 s against 201 s, 58 s of that waiting for iCloud on
  mobile data; on a 123-photo library 8 s against 12 s. A record is dropped
  when the photo is edited or the rules change. The file (`ScanStore.swift`,
  new, add it to your target) lives in the app's private Application Support
  folder under iOS data protection, is excluded from iCloud and computer
  backups, is never sent anywhere, and is deleted when a different account
  signs in. `ScanStore.enabled` turns it off. `summary` gains `storeDecided`,
  `storeCloudSkipped`, `storeWritten` and `storeRecords`; absent when the
  store is off. The console summary gains a `store` line.

- **Why a photo scored what it did.** `onGalleryMatchFound` gains
  `scoreParts` (each signal 0–1: `quality`, `pose`, `light`, `size`, `mouth`,
  `eyes`, `brow`, `sharp`), `scorePenalties` (what pulled the score down, for
  example `["closed smile", "cap"]`) and `scoreFilter` (what set it to 0, for
  example `sunglasses`). The page sends them, with each selected photo's
  `type`, `distance`, `score` and grid position, to Swan's analytics. No photo
  ids, no images.

- **Score badge on the grid.** Each tile shows the host's `score` (0–1, two
  decimals) in its bottom-left corner, the number that sets the grid's order
  and the pre-selection, so the ranking can be reviewed on the phone. Behind
  `SHOW_SCORE_BADGE` in `galleryConstants.ts`, on in this release; it is
  compiled into the page, so removing it is a release with the switch off.
  Tiles from hosts that send no score show nothing.

### Changed

- **Each iCloud download gets 30 s on mobile data** (20 s on Wi-Fi, as
  before): a 0.5 MB copy measured 8 to 17 s on mobile data and a matched photo
  was lost at 20 s. Sizing an original keeps its 20 s.

---

## [1.3.4] — 2026-10-27

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended.** Older controllers keep working; without the update, iCloud
photos with a small face are matched on too small a copy (see Fixed), the
flat-face ranking does not apply, and the new fields are not sent.

```
https://swan-mobile-web-component.swan.so/v1.3.4/index.html
```

### Added

- **Photo dates in the scan summary.** `summary` gains:
  - `cloudFirstDownloadedDate` / `cloudLastDownloadedDate` — capture date of the
    first and last photo downloaded from iCloud, and `cloudFirstDownloadedAtMs`
    / `cloudLastDownloadedAtMs` — when each landed, in ms from the start of the
    scan.
  - `matchedFirstDate` / `matchedLastDate` — capture date of the newest and
    oldest matched photo (the scan runs newest first).

  Dates are `yyyy-MM-dd`, in the phone's time zone. A field is left out when
  there is nothing to report — no iCloud downloads, or no matches. The date a
  photo was added to the library is not available from iOS.

- **Flat face first.** A selfie from the library whose head is pitched more
  than 15° up or down, or turned more than 20°, is ranked below every level
  selfie: it keeps 0.6 of its Muse score, in the lower band, like a cap. Never
  hidden. Fronts and sides are not affected — a side view has the head turned
  by definition. Every match line in the console shows `head yaw N° pitch N°`;
  `summary.tilted` counts the lowered matches.

- **Camera selfie held to the same angles.** `selfie-not-frontal` is now sent
  for a head tilted more than 15° (was 25°); the 20° turn limit is unchanged.
  The two limits are one pair of constants in the controller.

- **More in `summary`:** `tilted` (above), `sizedByPixels` (matches shown on
  pixel count because the original was too slow to size, see Changed),
  `cloudParallel` (downloads in flight at once on this scan: 3 on mobile data,
  6 on Wi-Fi) and `cloudFailures`, why iCloud downloads failed, as counts by
  reason: `diskFull` (Photos refuses every download when the phone is nearly
  out of space, iOS error "Disk space is very low"; freeing space is the only
  fix), `timedOut`, `other`. Left out when nothing failed. The console summary
  line shows the same breakdown after "failed". The expression reader also logs where the eyes point (`gaze up /
  down / side` on the match line, three eval CSV columns); information only,
  no rule uses it.

### Changed

- **iCloud downloads are the scan's own size.** A full-length candidate is
  fetched at 1536 px, as a local photo is loaded, about 0.5 MB instead of
  2560 px and about 1.2 MB. A bigger copy is fetched only when the small copy
  says the face will be under the 120 px floor, or after a match for the body
  check. On a slow line three downloads run at once on mobile data (six on
  Wi-Fi): on a 250 KB/s connection six at once each took over 12 s and most
  timed out.

- **Sizing an iCloud original gets 20 s** (was 10), and a matched photo whose
  original still cannot be sized in time is shown on its pixel count when the
  original cannot be over the 10 MB cap (30 megapixels or under; a phone's
  24 MP default is 24.5 MP). 48 MP and ProRAW photos are hidden as before.

### Fixed

- **The bigger copy for a small face was never fetched for an iCloud photo.**
  The fetch reset the flag that said the photo came from iCloud, so a face
  under the floor was matched on the 1536 px copy, or skipped as too small,
  instead of on a larger one. Present since the iCloud pass in 1.3.2.

---

## [1.3.3] — 2026-10-23

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended.** The 1.3.2 controller keeps working with this page; without the
update, the fix and the controller changes below do not apply.

```
https://swan-mobile-web-component.swan.so/v1.3.3/index.html
```

### Controller

- **Fixed: photos without a Live, HDR or depth flag were never scanned.** The
  screenshot filter asked Photos for "images whose screenshot bit is not set",
  and Photos answered with "images that have no subtype bits at all". Every
  photo saved from another app (Slack, WhatsApp, Files), AirDropped, or taken
  with Live Photos off was dropped before the scan began and counted in the
  log as a skipped screenshot. On one test library that was 24 of 113 photos;
  on another, 2,746 of 14,989. Screenshots are now filtered in code from each
  photo's own flag; nothing else is skipped. The log's "screenshots skipped"
  count is now real screenshots only. A first scan after the update covers
  more photos and takes longer.
- **iCloud photos: more of them, and a longer wait when they are all there is.**
  Up to 200 on Wi-Fi and 100 on mobile data, Low Data Mode included (1.3.2:
  100, 50, none). The scan still waits 30 seconds after the local pass, and
  longer, up to 90 seconds, only while a photo the small copy confirmed is
  still coming down; a library that is all in iCloud has nothing to match
  until those arrive. Each download gets 20 seconds instead of 10: on one
  Wi-Fi library full-length downloads took 7 to 9.7 seconds and six were cut
  off at 10. Originals are sized for upload in Low Data Mode too. `summary`
  gains `cloudWaitMs`, how long the scan waited after the local pass.
- **`memoryPeakMB`** is now reported by the shipped controller. It was listed
  under 1.3.2 but missing from that file.

### Changed

- **No match: five photos instead of three.** When the search finds nothing,
  the camera now takes two front, two side and one selfie — the same set the
  picker asks for — in that order, each uploaded as its type. The row above the
  camera lists the types in the picker's order and counts them ("Selfie ·
  Front 1/2 · Side 0/2"), and the second front and side say "One more from the
  front" / "side".
- **No-match text by photo access.** Full access: "We need a few more
  photos." / "We couldn't find enough clear, full-length photos of you. Take
  the rest now." Limited access: "These don't match your selfie." / "Choose
  different photos of you, or take new ones now." — new keys
  `capturePage.limitedHeadingTitle` and `limitedSubHeadingTitle`. The camera
  button (`capturePage.buttonText`) is "Take new photos", on the no-match
  screen and on Take it now.
  **If your `ViewController.swift` sends its own `capturePage` text** — the
  earlier sample did, asking for three photos "taken automatically after a
  countdown" — remove that block: it overrides the new text and no longer
  describes the screen. The current sample sends none.
- **The photo screens no longer promise a countdown.** The default
  `capturePage` and `topUpPage` subtitles drop "takes itself after a
  countdown": on the rear camera the photo is taken at once.

---

## [1.3.2] — 2026-10-22

**Mobile iOS only.** The npm package is unchanged. **Controller: update
recommended.** The 1.3.0 and 1.3.1 controllers keep working with this page;
without the update, the four controller points below do not apply.

```
https://swan-mobile-web-component.swan.so/v1.3.2/index.html
```

### Controller

- **Photos that are only in iCloud are searched too.** During the scan, iCloud
  photos whose thumbnail looks like a selfie or one standing person are
  fetched: a 30 KB copy first to confirm one person, then the photo itself
  (1536 px for a selfie, 2560 px for a standing shot). Up to 100 on Wi-Fi, 50
  on mobile data, none in Low Data Mode. The scan waits at most 30 seconds
  after the local pass for downloads still in progress. Downloads are held
  compressed until the scan reads them. `onGalleryScanComplete` `skipped` and
  `summary` gain `cloudFullLength`, `cloudPreviewOut`, `cloudLargerDownloads`
  and `cloudOnMobile`.
- **The sign-in screen waits for the page.** The web view is created after
  Continue and the sign-in screen stays up, with a spinner, until the page
  reports ready. If the page fails or takes more than 30 seconds, the screen
  shows the reason and a Try again that reloads the page only.
- **Selfie frames are reported.** `summary` gains `frameQualities`,
  `blendSpread` and `blendShift`, so a reference built from the wrong frames
  can be seen in analytics.
- **Scan memory is reported** as `memoryPeakMB` in `summary`.

### Changed

- **The selfie guide runs on the CPU (wasm) instead of WebGL.** The first run
  on a new phone no longer compiles shaders, which took 14 to 20 seconds on
  test phones; the guide is ready in under 100 ms and each check is faster.

---

## [1.3.1] — 2026-10-22

**Mobile iOS only.** The npm package is unchanged. **Controller: no update
needed.**

```
https://swan-mobile-web-component.swan.so/v1.3.1/index.html
```

### Changed

- **Building a Muse waits up to 10 minutes,** up from 6, before reporting "The
  build is taking longer than expected." Builds that take longer than six
  minutes now finish on screen instead of failing.

### Added

- **Text around the photo count.** The search progress line, "Looking through
  your photos… 13 of 1567", takes `searchingPage.progressPreText` before the
  count and `progressPostText` after it. On the picker, `scanningStatusText`
  stays the text before the count and `scanningStatusPostText` is added after
  it. Defaults keep today's wording.
- **Rear camera for the photos taken in the flow.** The three photos taken
  when no match is found, and "Take it now" for a missing selfie, front or side
  photo, get a switch between the front and rear camera. The front camera stays
  the default; on the rear one the photo is taken at once, with no countdown,
  since someone else is holding the phone. The first selfie, the one photos are
  matched against, stays on the front camera. The switch shows only on phones
  with two cameras; `common.switchCameraText` labels it.

### Fixed

- **Photos taken in the flow were cut to a square.** The camera was asked for a
  square picture, so a full-length front or side photo lost the head or the
  feet. These photos now keep the camera's upright shape. The first selfie,
  used only for its face, is unchanged.

---

## [1.3.0] — 2026-10-22

**Mobile iOS only.** The npm package is unchanged.

**Controller: update needed for the new matching and ranking.** Add to the
app target, next to `ViewController.swift`:

- `FaceRecognition.swift` and `FaceExpression.swift`
- the `FaceModels` folder (face matcher package and `face_landmarker.task`)
- `PrivacyInfo.xcprivacy` (TestFlight requires it anyway)
- the pod `MediaPipeTasksVision 0.10.21` via CocoaPods, then open the
  `.xcworkspace`. Swift Package Manager is not an option for this framework;
  App Store Connect rejects it.

The 1.2.0 controller keeps working with this page, without the changes below.

```
https://swan-mobile-web-component.swan.so/v1.3.0/index.html
```

### Finding the shopper's photos

- Photos are matched on the face, with a face recognition model that runs on
  the phone. Lighting, clothes and framing no longer sway the result.
- Knee-length photos count, not only head to toe. Seated photos do not.
- Mirror photos count when everyone in the frame is the shopper.
- Borderline matches are decided at the end of the scan, so a tile never
  disappears once shown. `onGalleryScanComplete` gains `dropped`.
- Scanning carries on when the app is in the background.

### Choosing the best ones

- Left out: sunglasses, a hand over the face, eyes closed or a wink, the face
  cut by the frame, heavy blur.
- Ranked lower, below every clean photo: caps, smiles (closed lips lower,
  teeth or laughing lower still), wide eyes, an open mouth, a black or blown
  exposure. `score` is 0.5 or more for a clean face, under 0.5 otherwise.
- Ranked a little lower: suits, jackets, ties, sarees, gowns, and busy prints
  or drape. Plain clothes win.
- Repeated shots are pre-selected once. They share a `dupGroup` on
  `onGalleryMatchFound`; all stay in the grid.
- When the scan ends, the best photo of each type the Muse needs (1 selfie, 2
  front, 2 side) is pre-selected and moved to the front, and the rest of the
  grid follows by rank. The user can change any of it. `onImageSelect` fires
  with `auto: true`; `onGalleryMatchFound` gains `distance` and `score`.
- A side photo is one turned 45 degrees or more from the camera.

### Selfie

- A guide oval over the camera: one hint at a time, green when the face fits,
  and the button enables only then. Green holds through small movements. In
  a dark room the screen lights the face and flashes white on capture.
- A selfie with another person in it, looking away, or too blurred to match
  from is sent back for a retake with the reason shown. New
  `onGalleryScanComplete` errors: `several-faces-in-selfie`,
  `selfie-not-frontal`, `selfie-too-blurry`.
- Two silent frames are taken while the face fits, and the three are combined
  into one steady reference for matching. The tapped one stays the selfie the
  user sees. New `GALLERY_SCAN_START` field `referenceImages`.
- New text keys under `selfiePage` for the hints and retake reasons.

### Other

- Upload starts when Build is tapped, not in the background.
- Muse builds get six minutes before the page gives up, up from three.
- `onGalleryScanComplete` carries `summary`, the scan's counts and timings,
  for analytics.

---

## [1.2.0] — 2026-10-07

**Controller: update to the 1.2.0 `ViewController.swift`** to send original
photos and Live Photos. The previous controller keeps working with this
release, uploading re-encoded copies as before.

```
https://swan-mobile-web-component.swan.so/v1.2.0/index.html
```

Published the same day as 1.1.0, which has everything below except the first
screen. Both folders stay available.

### Added

- **Original files.** Photos are uploaded as the original files from the
  library, not re-encoded copies. A photo whose original is over 10MB is not
  shown in the results.
- **Live Photos.** The motion is sent alongside the photo. Until our servers
  accept the video format, the photo uploads on its own and the Muse builds as
  normal.
- **One photo at a time.** Each photo uploads on its own, and `onUploadEnd`
  fires after every file, including failures.
- **Selfies stored only in iCloud are searched.** When a thumbnail looks like a
  selfie, a small copy is downloaded over Wi-Fi, at most 40 per scan, and put
  through the same checks. Not in Low Data Mode.
- **A months-back setting** at the top of `ViewController.swift`, next to the
  email, token and height: how far back the library search reaches, 12 by
  default.

### Changed

- **Gallery Pick opens on the "Create your Muse" screen.** It explains the flow,
  and Start leads into it.
- **Photos with anyone else in them are left out.** People far in the
  background don't count.
- **Full-length photos must show the whole body,** head to toe.
- **Front and side photos are told apart by body position,** so a side-on body
  with the face turned to the camera counts as a side photo.
- **A selfie is judged the same way** whether the phone was held upright or
  sideways.
- **`token` and `userDetails` are required.** `userDetails` must include `email`
  and `shopDomain`. Without them nothing uploads, and Build reports an `onError`
  with stage `config`.
- **Requires iOS 17 or later.**

---

---

## [1.0.130] — 2026-09-04

Bug fixes. No changes needed on your side.

```bash
npm install @swan-admin/swan-web-component@1.0.130
```

### Fixed

- **Height in feet returned `cm: 0`.** Onboarding emitted
  `{ cm: 0, ft: 6, inch: 3 }` because feet were never converted. It now returns
  the converted value, e.g. `{ cm: 191, ft: 6, inch: 3 }`. `ft` and `inch` are
  unchanged, so existing parsing keeps working.

- **Endless loading screen after an out-of-range height.** BodyScan reported the
  error but left the spinner running. It now shows an error screen with a retry,
  and keeps showing it while the height is still invalid.

- **Face scan cut prompts short.** A stage could advance twice in quick
  succession, restarting the voiceover and skipping ahead. Each prompt now plays
  through and each stage advances once.

---

## [1.0.129] — 2026-09-02

### Fixed

- **The educational flow no longer renders a blank screen when `startStep` is
  outside 1-3.** Passing `0` in particular left the screen empty with no way to
  continue and no `onComplete`; out-of-range values now start at the first screen.

---

## [1.0.128] — 2026-08-25

Adds two display options. No breaking changes — both default to the previous
behaviour, so nothing changes unless you opt in.

```bash
npm install @swan-admin/swan-web-component@1.0.128
```

### Added

- **Hide the onboarding progress bar.**

  ```jsx
  <Onboarding steps={steps} showProgressBar={false} />
  ```

- **Hide or customise the heading on the phone-model screen.**

  ```jsx
  <FocalLength showTitle={false} />              // hide it
  <FocalLength title="Select your phone" />      // custom text
  ```

---

## [1.0.127] — 2026-08-25

Drop-in patch release. No breaking changes — nothing in your integration needs
to change.

```bash
npm install @swan-admin/swan-web-component@1.0.127
```

### Fixed

- **Camera-blocked message now tells users how to fix it.** Denying camera access
  previously showed "camera already in use — try closing your browser", which
  didn't apply. It now shows where to re-enable permissions.

- **The camera dialog uses your branding.** Fonts and colours from your `config`
  are applied — it previously fell back to the SDK's defaults.

- **Progress screen no longer flips back to the live camera.** The "measurements
  are being taken" screen now stays up until results return, instead of resetting
  mid-wait and looking like a failed scan.

- **Drawers stay put.** The scan drawer could be pushed off-screen once the
  camera started, or render invisible on iOS Safari. Both fixed, including in
  embedded hosts like Shopify Remix.


- **Scans work without WebGL.** Devices with no usable WebGL now fall back to CPU
  instead of failing to start. Slower frame rate, but the scan completes.


