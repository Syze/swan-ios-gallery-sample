# Gallery Pick — iOS controller notes for 1.3.18

What the native code does on the phone, what it is built from, how each part
is licensed, and what leaves the device. Companion to `CHANGELOG.md` and
`GALLERY_PICK.md`.

## As a Swift package

The files below ship as the `SwanGalleryPick` Swift package
(`https://github.com/Syze/ios-gallerypick-sdk`, versions are git tags; the
package README has the install steps). A host adds the package to its app
target, links `PhotosUI`, copies the privacy manifest and keeps its own
`ViewController` and sign-in. The package brings MediaPipe and the four models
with it, so none of the rows below is copied into the host. What each file
does, what it is built from, what runs on the phone and what leaves it are
the same as described here; the only differences are mechanical: the scan
state sits on the package's `ScanEngine` instead of the view controller, the
tuning values are `ScanSettings`, and the scan report's destination is part
of the package: reports are posted by default for every build, labelled
sandbox or production from the page URL, and `SwanConfiguration.logs` set to
false turns them off. The `sdk-demo`
branch of the sample is the host app written this way.

## Files

All of them are in `native-samples/`, and inside the package under
`Sources/SwanGalleryPick/`. The MediaPipe framework is a Swift
package dependency of the app target (last row), not a pod.

| File | Role |
|---|---|
| `ViewController.swift` | Settings, hosts the web page, answers its messages; `handleCallback` receives the flow's callbacks. |
| `GallerySettings.swift` | The scan's tuning values (gates, curves, limits) and the small rules that read them. |
| `GalleryScan.swift`, `LibraryScan.swift` | The library scan: the reference selfie, photo access, each photo, the iCloud pass, the end-of-scan checks, the results. |
| `FaceVision.swift` | Loads photos, checks the selfie, matches faces, checks the body. A photo with no face on the render gets a second look at the head, cut from the largest copy on the phone (`scanFaceRetryEnabled`). |
| `MuseScore.swift` | Scores a matched photo for the Muse (the selfie score and its gates). |
| `GalleryPhotos.swift` | Serves photos to the page: thumbnails, originals, captures, analysis. A camera shot is judged as the scan would, and must be the shopper in the selfie (`captureIdentityCheck`, `GallerySettings.swift`); a side passes under `sessionRescueMaxDistance` (`captureSideRescueEnabled`), and a shot with no face gets a second look at the head (`captureFaceRetryEnabled`). |
| `Helpers.swift` | Small shared helpers. |
| `SwanEnvironment.swift` | The values that differ between a sandbox and a production build: page URL, session URL, key, scan report. |
| `ScanReport.swift` | Posts a JSON report of each scan to Swan's scan ingest; `SwanEnvironment` turns it off. |
| `FaceRecognition.swift` | Runs the face recognition model and compares faces. |
| `FaceExpression.swift` | Reads facial expression (smile, blink, brows, eyes, iris size) from a face crop. |
| `FaceCover.swift` | Reads what covers a selfie's face (hairline band, jaw band, face oval) from a face crop. |
| `BodyScore.swift` | Scores a front or side photo on the body: how well the clothes show the shape of the torso, legs and arms, the pose, the sharpness, and the outfit colour. |
| `BodyObjects.swift` | Finds bags, umbrellas, bicycles and furniture that may cover the body. |
| `ScanStore.swift` | Keeps what the scan learned about each photo between scans, on the phone only. |
| `FaceModels/FaceRecognitionSFace.mlpackage` | The face recognition model, 9.3 MB, Core ML format. |
| `FaceModels/face_landmarker.task` | The expression model, 3.7 MB. |
| `FaceModels/selfie_multiclass_256x256.tflite` | The face cover model, 16.4 MB. Must be a member of the app target. |
| `FaceModels/efficientdet_lite0.tflite` | The object model, 4.6 MB. Must be a member of the app target. |
| `PrivacyInfo.xcprivacy` | Apple's privacy manifest, listing the system APIs the code calls and why. |
| Swift package `https://github.com/google-ai-edge/mediapipe`, exact version 1.4.0, product `MediaPipeTasksVision` | The framework that runs the expression, face cover and object models. Needs Xcode 27 or later: the package's Swift interfaces are written by that compiler and Xcode 26 cannot read them. Pin the exact version; a newer MediaPipe is a change to test, not to pick up by accident. |
| Link `PhotosUI.framework` | The limited-access picker. Must be linked by the app target (Link Binary With Libraries, or `-framework PhotosUI`): the import alone does not link it, and without it the picker call ends the app. |

## What is used, and its licence

| Component | Made by | Licence | Where it runs |
|---|---|---|---|
| SFace face recognition model, from the OpenCV Model Zoo, converted to Core ML | OpenCV | Apache 2.0, commercial use allowed | On the phone, Core ML, CPU and Neural Engine |
| MediaPipe Face Landmarker model (`face_landmarker.task`) | Google | Apache 2.0 | On the phone, CPU |
| MediaPipe Multiclass Selfie Segmenter model (`selfie_multiclass_256x256.tflite`) | Google | Apache 2.0 | On the phone, CPU |
| MediaPipe EfficientDet-Lite0 object detector, int8 (`efficientdet_lite0.tflite`) | Google | Apache 2.0 | On the phone, CPU |
| MediaPipe Tasks Vision framework 1.4.0, with its TensorFlow Lite runtime | Google | Apache 2.0, licence text ships in the package | On the phone |
| Vision, Core ML, Photos, WebKit, SensitiveContentAnalysis, Network | Apple | Part of iOS | On the phone |

Nothing else is added. No third-party analytics SDK and no third-party
network library are in the controller. The licence texts for the MediaPipe
frameworks are in the package checkout (Xcode's `SourcePackages` folder under
DerivedData, or `swift package` output); keep the OpenCV Model Zoo's Apache 2.0
notice with the SFace package when the app ships.

Not used, on purpose: InsightFace models, which are licensed for
non-commercial use only.

## What runs on the phone

Every step of finding and filtering photos is on the device:

1. The library is read with the Photos framework, newest first, within the
   months-back window. A photo that is only in iCloud is judged from the
   thumbnail the phone keeps; if it looks like a selfie or one standing person,
   the phone asks iCloud for a 30 KB copy to confirm one person, then for the
   photo itself at the scan's own size (1536 px, about 0.5 MB), or a larger
   copy when the face would otherwise be too small to compare. These are Apple
   Photos downloads of the user's own photos, on Wi-Fi or mobile data, Low
   Data Mode included, up to 200 per scan on either, six
   at a time on Wi-Fi and three on mobile data, each given 20 seconds on Wi-Fi
   and 30 on mobile data. The cap goes to the best thumbnails first: a selfie
   or a lone person at least 0.6 of the frame tall starts at once, a shorter
   one waits for the local pass to end and starts tallest first in the room
   left (`cloudStrongFirst`, `cloudStrongLine`). After three small copies in a
   row time out or fail, no more start, the queued ones are dropped and the
   scan ends at once (`cloudSlowLinkEnabled`, `cloudSlowLinkTimeouts`).
   Otherwise the scan waits 30 seconds after
   the local pass for
   downloads still in progress, and up to 90 seconds while a photo the small
   copy confirmed is still coming down (a library that is all in iCloud has
   nothing to match until then). Past that limit nothing more is fetched, not
   even the bigger copy a small face would otherwise get (`cloudHardStop`).
   The small copy's shoulders and face angle say front, side or unsure, and
   full copies are fetched from a pool by need: sides first while fewer than
   `cloudSideEnough` are in, clear fronts last once `cloudFrontEnough` are in
   and, with `cloudFrontSkipWhenEnough`, not at all (`cloudTypeFromPreview`).
   A match from the last scan for the email is replayed without a download
   when the scan store's face vectors still match the selfie
   (`cloudReplayMatches`, `ReplayStore`), so a further pass reaches new photos.
   All are constants in the controller.
   Downloads still queued when that wait ends are cancelled; nothing is
   fetched once the scan is over.
2. Faces are found with Apple Vision. Group photos, photos with other people or
   an animal beside the shopper (`animalBesideDrops`),
   faces too small, and photos that are not head to toe are dropped here. One
   exception: a side cut at the knee (head, both knees, no ankle, shoulders
   turned) passes as a knee-length side and is sent with `kneeUp: true`, which
   the page picks only when no head-to-toe side is left (`kneeLengthSidesEnabled`);
   fronts and three-quarters must be head to toe. Each remaining photo is sorted by shape: a selfie is
   a face with no knee or ankle in frame and eye spacing of 60 px or more in
   the original (from the Vision eye landmarks); a full-length photo is
   front, three-quarter (turned 30° to 45°, by the shoulders) or side (45°
   and over).
3. Each remaining face is compared with the selfie by the SFace model. A
   distance under 0.60 is a match. Borderline matches are decided at the end
   of the scan. A side between 0.60 and 0.75 is scored all the same and kept
   aside: it joins the matches at the end when a match at 0.50 or under was
   taken within two minutes of it in the same clothes (torso colour; a selfie
   anchor has no torso read, so identity and time alone decide), since a 90°
   profile often reads just over the cut (`sessionRescueEnabled`). It is sent
   with the held-back matches, with its real distance, and the scan report
   marks it `rescuedBy` the match. A side kept aside that finds no such
   anchor is held against the nearest face among the scan's own matches
   under the cut instead, and joins them under 0.55 to one of them
   (`matchedFaceRescueEnabled`, `matchedFaceRescueDistance`); the report
   says "matched-face rescue".
4. Matches are scored for the Muse with Apple Vision (face quality, pose,
   head angle, light, sharpness, hats, sunglasses, hands, clothing) and the
   MediaPipe expression model (smile, blink, brows, eyes, iris size, the
   head's angle to the camera; eye direction is logged but not used). Some
   are dropped, the rest ranked. A selfie also meets the v2 gates and is
   dropped when the head is pitched over 15° (MediaPipe's reading) or turned
   over 20°, the mouth is open, teeth show without a
   smile, the face is very dark or blown out or touches the frame's edge,
   the camera was under 25 cm away, or the original carries no camera data.
   The distance comes from the iris size and the focal length in the
   original's metadata, read from the phone's copy of the file; a photo
   without metadata is read as a phone's front camera. A smile showing teeth
   ranks low. A selfie none of those gates dropped is also dropped when a
   cap or hat is on, or when the MediaPipe multiclass selfie segmenter, run
   on the head crop at 256 px, finds clothes or an accessory over the
   hairline band or the jaw band, or anything but skin and hair inside the
   face oval (a hood, scarf, mask or object; eyeglasses pass). A match of
   any type is dropped when Vision's classifier reads it as a document (an
   ID card, passport or page with the face on it), or when its document
   detector finds a page with the face inside it and the classifier half
   agrees. Repeated shots are grouped with Apple's image fingerprint.
   A selfie that passed every gate is then scored the v2 way: six groups
   (head pose, a camera held below the face and camera distance from the
   iris size, light, gaze, expression,
   how much of the face is visible, detail), each the lowest of its
   readings, combined by a weighted geometric mean into T from 0 to 1; T at
   0.70 or more is Tier A, and a selfie whose eyes are under 90 px apart in
   the original is Tier B whatever its T. A front, three-quarter or side is
   scored on the body instead of the face: Vision's person segmentation and
   the pose joints give how close the outline sits to the torso, legs and
   arms, the contrast and light on each, and the pose (sitting, leaning,
   crossed arms); Vision's whole-photo labels cap a region a garment hides
   (a suit, sherwani, gown or sari); the MediaPipe object detector finds a
   bag, umbrella, bicycle or chair over the body. These combine into T from
   0 to 1: Tier A at 0.60, usable down to 0.45. A body under 400 px tall,
   blurred, a quarter or more under objects, or in a loose outfit is not
   usable; one whose torso width could not be read keeps its T but gets no
   tier, so it is never pre-selected (`torsoUnreadNoTier`); so does one that
   sits (`sittingNoTier`), read first from the flat joints and, for a photo
   about to get a tier, from Vision's 3D body pose, where a thigh swung past
   55° from the torso line or a knee bent under 55° means sitting whatever
   the camera angle (`sittingDepthEnabled`). A true profile,
   with the shoulders on one spot, reads its torso from the body's depth
   instead, the arm included, against a fitted body's depth
   (`profileTorsoReadEnabled`, `profileTorsoDepth`), so a 90° side can be
   scored and picked; a side turned 45–70°, where the near arm covers the
   torso, takes a neutral torso and Tier B at most when it stands head to toe
   with its legs read (`sideTorsoNeutralEnabled`, `sideTorsoNeutral`); the arms take the torso's fit there, and the
   loose-garment legs check is skipped, since the legs stack side-on
   (`looseGarmentSkipsProfiles`). The face
   filters do not apply to these photos. The mean colour of the top and the
   trousers is sent with each, so the page can tell two outfits apart. Each
   match also gets an order for the grid: Tier A above
   Tier B, and within Tier A the score with how recent the photo is and, for
   a selfie, whether the user marked it a favourite, edited it or kept it
   from a burst (flags on the library record, no image work). A borderline
   match the gap rule would withdraw is kept when its face sits under 0.48
   from one of the user's sure matches, since photos of one person sit
   closer to each other than to a quick selfie.
5. The page shows the grid in that order and pre-selects five: the top Tier
   A selfie (a wide-eyed one only when no other is left), and two fronts and
   two sides, each usable (0.45 and over), with the second of each from a
   different session, at least an hour from the first, or from the same
   session in a clearly different outfit. Selfies follow the picks, then the
   fronts and sides. The pre-selected fronts and sides stay selected; the
   selfie can be swapped.

All models load from the app bundle. No model, image, face measurement or
score is sent anywhere during steps 1 to 5. The iCloud downloads in step 1 go
from Apple's servers to the phone through the Photos framework; Swan is not
involved in them.

Between scans the controller keeps one record per photo it has judged, in the
app's private Application Support folder: either a verdict that does not
depend on the selfie (no face, with or without the second look at the head, a
group, face too small, not head to toe, only in iCloud and not worth a download,
and so on) or, for a photo that could
match somebody, the face vectors of its faces (128 numbers per face, up to
three faces). The next scan for the same account counts the known photos
without loading them and compares the new selfie with the stored vectors;
only a possible match is loaded and goes through steps 2 to 4 in full, so
every rule that decides a match runs on the real photo. An iCloud photo is
therefore downloaded once in its life, and after that only when it matches.
A record is dropped when the photo is edited or when the rules change. The
file is under iOS data protection, excluded from iCloud and computer backups,
never sent anywhere, and deleted when a different account signs in. About
0.6 KB per photo. `ScanStore.enabled` in `ScanStore.swift` turns it off, and
the scan is then exactly what it was.

## What leaves the phone, and when

Only when the user taps Build, and only to Swan's servers:

- The photos the user has selected, as the original files, plus the paired
  video of a Live Photo. A front or side in which the shopper is small in the
  with other people in it, scored from the shopper's crop, goes as that crop
  instead (`uploadCropEnabled`, `uploadCropGroupOnly`): the box the scan decided
  at match time, cut from the full-size file, as a JPEG with the file's camera
  metadata, without its depth data. With the others all on one side of the
  shopper, the box is the photo cut at that side only, full height with the view
  kept (`uploadCropEdge`); otherwise the tight box around the shopper. The grid tile and the full view show the same
  crop (`uploadCropShown`), so what the user picked is what goes up. The crop
  boxes live in the host's analysis store, which a scan start keeps (a "Load
  more" pass is a scan start, with the grid still on screen) and which
  `GALLERY_RESET` and a reloaded page clear.
- The selfie taken in the flow.
- The user's email and the brand token, to register the uploads.
- With each photo, its role (selfie, front, side, full length), which the
  phone worked out.

Analytics events carry counts, timings, the photo-library permission the user
granted (full, limited or denied) and the scan summary (how many photos
fell to each rule). They never carry images, face data, scores per photo or
photo identifiers.

Never sent: face embeddings, expression readings, the library scan results
for photos the user did not select, or anything from photos that were
dropped. Verdicts and face embeddings stay on the phone between scans, in the
app's private folder described above; everything else exists only in memory
during the scan.

## Scan report

| Setting | Sandbox | Production | What it does when set |
|---|---|---|---|
| `scanReport` in `SwanEnvironment.swift` | set | set (nil turns it off) | Posts one JSON report per scan to Swan's scan ingest (`devphotoingest.api.swanvision.ai`, with its ingest key, gzipped, retried on server and network errors): each match with its score and readings, the withdrawn matches and why, the end-of-scan checks (usual eye openness, usual sharpness, gaze resting point), the page's picks, the scan summary and the phone model. Photo ids are cut to 8 characters, except `dupGroup`, which carries the full photo identifier. No images, face embeddings or tokens; the signed-in email goes along as `account`, which the ingest lists scans by (`GET /v1/scans?account=<email>`, or the Account box on its page); the User-Agent `photoApp/ios/<build>/<env>` tells the ingest the build and whether it was a sandbox or production one (`?env=`); it does hold each photo's face and body measurements (`scoreInputs`) and capture time, so treat it as personal data. |

The console shows errors only: a missing model file, the page not loading,
a photo that could not be read or served, the results store not saving. One
exception, Debug builds only: every session call (the sample's own token
minting in `SwanSession.swift`) prints its status and the server's message,
never the body or the key:

```
[swan/session] POST https://…/api/session -> HTTP 401 invalid publishable and secret key pair provided
```

A reply like that one means the key and the session address belong to
different environments, or the pair was changed on the backend.

The page has review switches of its own in `galleryConstants.ts`:
`SHOW_SCORE_BADGE` and `SHOW_ID_BADGE` put the score and the first 8
characters of the photo id on each tile, `SHOW_SCORE_DETAILS` adds the ⓘ
that opens the score sheet, and `SHOW_TIER_BADGE` adds the tier. All four
are off. They are compiled into the page, so turning them on is a release.

## Processing cost

Measured on an A16 iPhone over a library of 2,147 photos, 453 of them only in
iCloud: 88 to 102 seconds, 21 to 24 photos a second, with the expression model
adding 10 to 25 ms per matched photo. Peak memory for the app's own process was
230 to 295 MB; the web view runs in its own process. An iPhone 12 over 89
photos: 10 seconds, peak 244 MB. With the results kept from an earlier scan,
a second scan of a 3,533-photo library (741 only in iCloud) took 76 seconds
against 201 for the first, 58 of them waiting for iCloud on mobile data; the
local pass itself was about 18 seconds, with face detection and embedding
under a second, and peak memory 244 MB against 280. The iPhone 12 over 123
photos: 8 seconds against 12. The face cover read costs about 170 ms per
selfie it runs on, 2.5 seconds over 15 selfies on the iPhone 12, and raises
peak memory by 70 to 100 MB while it runs (322 MB on the iPhone 12 over 124
photos). Each photo is released after its checks;
iCloud downloads are held compressed, about 1 MB each, until read. The body
score adds about 8 seconds and the object read about 2 seconds over a
3,039-photo library, 25 to 30 ms per matched front or side for the
objects; that first scan took about 150 seconds and a rescan with
the results kept 31. The four models add 34 MB to the app; the MediaPipe
frameworks added about 40 MB to a debug build, less in a release build. A
debug build of the sample app is 73 MB.

## Permissions

- Photo library: read access, limited or full. With limited access only the
  chosen photos are scanned.
- Camera: for the selfie, requested by the web page through WebKit.
- The privacy manifest declares the file timestamp, user defaults, system
  boot time and disk space APIs, with Apple's standard reasons.
