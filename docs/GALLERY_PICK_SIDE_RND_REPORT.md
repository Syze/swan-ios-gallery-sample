# Side photos: recognising the shopper without a full face

R&D report, 2 December 2026. Covers the work on side (profile) photos in the
gallery pick: why they were rejected, what was changed, what was measured and
found not to work, and what is still open.

## Summary

- A side photo shows half a face. The face model reads it at a distance of
  0.60 to 0.78 against the selfie, against a match line of 0.60, so most true
  profiles land just outside. The body-side checks then had their own gaps:
  a profile's torso could not be measured, and a profile in trousers read as a
  loose garment.
- The identity question stays with the face. We measured whether the body's
  proportions could stand in for it and the answer is no: one person's own
  proportions change more from photo to photo than people differ from each
  other.
- The practical gains came from **filtering**, as the question suggested:
  five rules, each behind its own switch, that let a side photo through the
  checks it was failing for the wrong reason, plus one that uses the session
  (time and clothes) to accept a side whose face reads just over the line.
- Verified on a phone: a staged selfie followed by a 90° side went from
  rejected to accepted as a usable side.

## What a side photo looks like to the pipeline

| Step | What it reads | Why a profile struggles |
|---|---|---|
| Face detection | Finds the face box | Fine down to about 70° of turn; a head turned fully away has no face and the photo is skipped as "no face". |
| Face landmarks | Five points (eyes, nose, mouth) | On a 90° profile one eye is hidden; the points are guessed and the alignment is poor. |
| Face distance | Compares the aligned face with the selfie, match under 0.60 | True profiles read 0.60–0.78. Head-only turned shots read 0.63–0.94. |
| Photo type | Shoulder spread over torso length | A profile's shoulders sit on one spot (spread 0.00–0.07), which is what makes it a "side". |
| Head to toe | Head, knees, ankles in frame | Same as a front. |
| Body score | Torso and leg outline against the joints | Side-on, the torso has no width to read and the legs overlap. |

The face distance is the only identity check in the pipeline. Everything after
it decides whether the photo is usable, not who is in it.

## Changes made (all on the dev build)

### 1. A profile's torso is read by depth

- Problem: the torso rows stop at the arm on a profile, read nothing, and the
  photo gets no tier ("torso unread"), so it can never be picked.
- Change: when the shoulders are under 0.20 of the torso length apart, the rows
  run through the whole silhouette and the depth is compared with a fitted
  body's depth (0.46 of the torso length), on the usual curve. The arms, which
  lie over the torso, take its fit.
- Measured on the ten labelled sets (237 photos): five verdicts change, all
  toward the backend's labels. Fitted profiles read 0.41–0.54 depth, loose
  outfits 0.57 and over.
- Switches: `profileTorsoReadEnabled`, `profileShoulderSpread`,
  `profileTorsoDepth`, `profileTorsoDepthMax`.

### 2. A true side before a three-quarter

- Problem: the different-session rule could give the second side slot to a
  three-quarter from another day while a Tier A true side from the first
  pick's session stayed in the grid, and locked picks kept the shopper from
  swapping it in.
- Change: a side slot takes a true side whenever one is available; the
  session rule applies among the true sides. Page only.
- Switch: `PRESELECT_TRUE_SIDE_FIRST`.

### 3. Sides cut at the knee are allowed

- Problem: a side framed to the knee failed the head-to-toe gate.
- Change: head, both knees, no ankle and shoulders turned passes as a
  knee-length side, scored without the shin reading, height estimated from the
  knee. The page ranks it after every head-to-toe photo and picks it only when
  no head-to-toe side is left. Fronts still need the ankle. Nothing in the UI.
- Switches: `kneeLengthSidesEnabled`, `kneeLengthKnees`,
  `kneeLengthHeightShare`.

### 4. Session rescue

- Problem: a 90° profile often reads 0.60–0.75, just over the match line, and
  is dropped as "no match" even when it was taken seconds after a sure match.
- Change: a side between 0.60 and 0.75 is scored all the same and kept aside.
  At the end of the scan it joins the matches when a match at 0.50 or under
  was taken within two minutes of it in the same clothes (torso colour within
  20 ΔE). A selfie anchor has no torso read, so identity and time alone decide
  there. The photo is sent with the held-back matches, with its real distance,
  so nothing on screen moves. Photos with other people, not head to toe,
  blurred, loose or otherwise gated never qualify.
- Phone test, staged selfie then a 90° side taken 28 seconds later:

  | Run | Side's face distance | Outcome |
  |---|---|---|
  | Before | 0.62 | No match |
  | Rule on, selfie anchor without outfit read | 0.62 | No match: the outfit check needed a torso colour on both photos, and a selfie has none |
  | Selfie-anchor fix | 0.62 | Still no match: the side scored 0, dropped by the loose-garment legs check (see 5) |
  | Legs check skipped on profiles | 0.64 | Matched, rescued by the selfie, Tier B, usable |

- Switches: `sessionRescueEnabled`, `sessionRescueMaxDistance`,
  `sessionRescueAnchorDistance`, `sessionRescueWindowSeconds`,
  `sessionRescueOutfitDeltaE`.

### 5. The loose-garment legs check is skipped on a profile

- Problem: seen side-on the legs stack, so the leg outline reads wide for the
  joints even in fitted trousers; the staged side above was dropped as "loose
  garment: legs fit 0.40".
- Change: the legs checks are skipped on a profile. The torso check (read by
  depth) and the garment labels still apply. A first cut that skipped the
  torso check too flipped two backend-loose profiles the wrong way, so it was
  narrowed.
- Measured on the labelled sets: no verdict changes.
- Switch: `looseGarmentSkipsProfiles`.

## What was measured and found not to work: body proportions as identity

Question: can the body's proportions tell the shopper from other people, so a
side photo could be accepted without a good face read?

Method: 214 photos of 10 people from the labelled sets, the phone's own render
and pose model. Nine scale-free length ratios per photo (legs to torso, thigh
to shin, hip to shoulder width, arm to torso, torso to height, head to torso,
upper to lower arm, knee height, shoulder height). For each ratio, the spread
within one person against the spread between people, then a nearest-person
test.

| Ratio | Spread within one person | Spread between people | Between ÷ within |
|---|---|---|---|
| legs ÷ torso | 0.235 | 0.104 | 0.44 |
| thigh ÷ shin | 0.337 | 0.079 | 0.23 |
| hip width ÷ shoulder width | 0.213 | 0.057 | 0.27 |
| arm ÷ torso | 0.166 | 0.042 | 0.25 |
| torso ÷ height | 0.105 | 0.031 | 0.30 |
| head ÷ torso | 0.077 | 0.022 | 0.28 |
| upper arm ÷ lower arm | 0.437 | 0.078 | 0.18 |
| knee height ÷ height | 0.089 | 0.030 | 0.34 |
| shoulder height ÷ height | 0.058 | 0.020 | 0.35 |

- Every ratio varies two to five times more within one person than between
  people. Restricting to fronts only, or sides only, gives the same picture.
- Nearest-person test on fronts, five ratios: right 23% of the time (chance
  10%). A side compared with the person's own fronts, the actual rescue case:
  right 28% of the time.
- Why: the joints are 2D. Camera height, distance, lens and a slight turn
  change every ratio more than bodies differ, and the pose model's joint
  placement wobbles by a few percent per photo, which is already the size of
  the gap between people.
- Conclusion: proportions cannot carry identity. A body-appearance model
  (person re-identification) would be the next step up, but such models key
  on clothing, which the outfit colour already covers, and would add a model
  to ship. Not pursued.

## What the face reads say about sides, from real scans

From the scan reports of one library (218 photos, three scans on 1 December):

- True sides that matched on their own: 0.26, 0.48, 0.55. The 0.55 one is a
  90° profile; so a full profile can match when the lighting and the visible
  eye are good.
- True side in the rescue band: 0.62–0.64 (the staged one).
- Head-only turned shots, no body in frame: 0.63, 0.66, 0.76, 0.78, 0.93,
  0.94. These fill no slot and the rules above leave them out on purpose.
- The two loose-garment sides in the same library (face 0.33 and 0.35) are
  not profiles and are still dropped by the garment rules; they are a
  clothing question, not a side question.

## Filtering, not processing

The identity decision is not changed by any of this work and should not be:
the face model is the only check that says "this is the shopper", and the
session rescue leans on it (a sure match at 0.50 or under, two minutes away,
same clothes) rather than replacing it. What changed is the set of filters
that were failing sides for reasons that do not apply side-on: torso width,
leg outline, the knee framing, the pick order. Each is a switch, each was
measured on the labelled sets before shipping, and together they move a side
from "rejected" to "usable" without lowering the match line.

Lowering the match line for sides alone (for example 0.65 for a photo typed
as a side) was considered and not done: the head-only turned shots sit in the
same band, and a side is typed by the shoulders only after the face has
matched, so the type is not available when the line is applied.

## Open items

- The session rescue is in the iOS sample, the Android sample and the web
  host, with docs and changelog, on the dev build. One phone test so far; more
  libraries should be scanned before it goes to production, in particular one
  where the anchor is a front rather than a selfie (that path uses the outfit
  colour).
- Web host gaps against iOS on sides: no face points on a pure profile (the
  web landmark model gives up where Vision guesses), a "cloak" label that
  falsely drops an oversized tee, and a knee at the frame edge that the web
  pose model misses.
- The two-minute window and the 0.50 anchor line are first values from one
  library; the scan reports (`sessionRescued` in the summary, `rescuedBy` in
  the trail) will show whether to widen or tighten them.
- Group photos are a separate line of work (cropping the shopper out), with
  its own report to follow.

## Where things are

- Controller: `native-samples/` in the package, mirrored in the iOS sample
  repo, the Android sample and the web host. Settings and their comments in
  `GallerySettings.swift` (and `.kt`, `gallerySettings.ts`).
- Docs: GALLERY_PICK_IOS_CONTROLLER.md (steps 3 and 5), GALLERY_PICK.md
  (release notes), CHANGELOG.md.
- Measurements: the fit-check tool and the proportion tool run on the
  labelled sets; the scan reports are on the scan ingest, listed by account.
