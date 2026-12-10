# GalleryPick — Text Configuration

**Status:** Implemented. Types check, package builds, resolver tested.
**Applies to:** the `GalleryPick` component only. Nothing else changes.

Defaults live in `src/components/galleryPick/galleryCopy.ts`; screens read them through
`useCopy()` in `GalleryCopyContext.tsx`.

---

## 1. The idea

Every page's text lives under that page's name. You change what you want, ignore the rest.

```js
config.content.galleryPick = {
  introPage: {
    headingTitle:    "Create your Acme twin.",
    subHeadingTitle: "Take a selfie and pick a few photos.",
    buttonText:      "Get started",
  },
  previewPage: {
    headingTitle: "Your twin is ready.",
  },
}
```

That's it. **92 names**: 84 across the 14 pages, plus 8 shared buttons and notes. Two of the 69 are optional overrides for generated headings (see §4).

**Every value is plain text.** No codes, no placeholders, no formatting rules.

---

## 2. The shape at a glance

```js
{
  content: {
    galleryPick: {

      common:             { …}   // buttons & notes that appear on many pages
      introPage:          { …}   // the drawer that introduces the flow
      genderPage:         { …}   // shown only when the host sends no gender
      heightPage:         { …}
      libraryIntroPage:   { …}   // how the search works, before photo access
      selfiePage:         { …}
      searchingPage:      { …}
      pickerPage:         { …}   // the main photo-picking screen
      photoTypeGuidePage: { …}   // a type the search did not find (was typeGuidePage)
      topUpCameraPage:    { …}   // the "Take it now" camera (was topUpPage)
      buildingPage:       { …}
      previewPage:        { …}
      failedPage:         { …}
      libraryBlockedPage: { …}
      cameraBlockedPage:  { …}
    }
  }
}
```

**The names mean the same thing on every page**, so once you've learned one you've learned all:

| Name | What it is |
|---|---|
| `headingTitle` | The big heading at the top |
| `subHeadingTitle` | The smaller line under it |
| `bodyText` | A paragraph in the middle of the page |
| `buttonText` | The main button |
| `captionText` | Text over the camera preview |
| `footerText` | The small grey line at the bottom |

---

## 3. Quick start

### React

```tsx
<GalleryPick
  token={sessionToken}
  config={{
    content: {
      galleryPick: {
        introPage:  { headingTitle: "Create your Acme twin.", buttonText: "Get started" },
        pickerPage: { buttonText: "Build my twin" },
      },
    },
  }}
  onComplete={handleComplete}
/>
```

### Native app (iOS / Android / React Native)

Nothing new to wire up — it travels inside the `config` you already send:

```json
{
  "type": "RENDER_COMPONENT",
  "componentName": "GalleryPick",
  "props": {
    "config": {
      "content": {
        "galleryPick": {
          "introPage": { "headingTitle": "Create your Acme twin." },
          "pickerPage": { "buttonText": "Build my twin" }
        }
      }
    }
  }
}
```

**Three rules, and that's all of them:**

1. Send only what you're changing. Everything else keeps its current text.
2. Names are case-sensitive — `buttonText`, not `buttontext`.
3. `""` hides a line. Leaving a name out keeps the default.

---

## 4. Every page

---

### `common` — appears on many pages

Change once, changes everywhere.

| Name | Current text |
|---|---|
| `poweredBy` | *(empty, hidden — set text, e.g. "Powered by Swan", to show it under each screen's footer)* |
| `privacyNote` | Nothing leaves your phone until you approve it. *(under the camera screens' button and the permission guides; empty hides it)* |
| `notUploadedNote` | Your photos haven't been uploaded. *(the picker's footer, the camera-blocked and failed screens; no longer under the Muse preview's Done — same switch)* |
| `keepAppOpenNote` | Keep the app open while this runs. |
| `tryAgainButton` | Try again |
| `retryButton` | Retry |
| `openSettingsButton` | Open Settings |
| `cameraStartingButton` | Starting camera… |
| `switchCameraText` | Switch camera |

---

### `introPage`

The drawer that slides up over the landing screen.

```
┌───────────────────────────┐
│ ┌───────────────────────┐ │
│ │ Create your Muse.  ←──┼─┼── headingTitle
│ │ Take a selfie & ... ←─┼─┼── subHeadingTitle
│ │ [      Start      ] ←─┼─┼── buttonText
│ │ About a minute. ... ←─┼─┼── footerText
│ └───────────────────────┘ │
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `headingTitle` | Create your Muse. |
| `subHeadingTitle` | Take a selfie and pick a few photos. We measure you and build your twin, so you can see anything in your size, on you. |
| `buttonText` | Start |
| `footerText` | About a minute. Nothing leaves your phone until you approve it. |

---

### `genderPage`

Shown only when the host's `userDetails.gender` is missing or not `"male"` /
`"female"`. With a usable value the screen is skipped, the same way a height
inside the range skips the ruler. Continue stays disabled until one option is
chosen.

```
┌───────────────────────────┐
│ Where do you shop?     ←──┼── headingTitle
│ It sets the body we... ←──┼── subHeadingTitle
│ [     Womenswear     ] ←──┼── womensButton
│ [      Menswear      ] ←──┼── mensButton
│ [      Continue      ] ←──┼── buttonText
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `headingTitle` | Where do you shop? |
| `subHeadingTitle` | It sets the body we build your Muse from. |
| `womensButton` | Womenswear |
| `mensButton` | Menswear |
| `buttonText` | Continue |

The two option labels are content, not fixed: a brand that words its
categories differently can change them. The value sent to the build is the
same either way.

---

### `heightPage`

```
┌───────────────────────────┐
│ How tall are you?      ←──┼── headingTitle
│ (subtitle, hidden)     ←──┼── subHeadingTitle
│        172 cm             │
│   ▏▎▍▌▋▊▉█▉▊▋▌▍▎▏      │
│     ( ft, in | cm )       │  (not editable — see §5)
│ [      Continue      ] ←──┼── buttonText
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `headingTitle` | How tall are you? |
| `subHeadingTitle` | *(empty, hidden)* |
| `buttonText` | Continue |

---

### `libraryIntroPage`

Shown after the questions and before the selfie, so the shopper knows what the
photo-access prompt is for. Behind `SHOW_LIBRARY_INTRO`. Five slides the shopper
swipes through (or taps the dots); the button stays off until the last slide.

```
┌───────────────────────────┐
│ <                         │
│ Take a selfie, so we  ←───┼── slide1Text … slide5Text (one per slide)
│ can recognise you.        │
│   ▢ ▢ ▢                   │
│   ▢ ▢ ▢   (search grid)   │  (not editable)
│   ▢ ▢ ▢                   │
│       • ○ ○ ○ ○           │  (page dots)
│ [      Continue      ] ←──┼── buttonText (off until slide 5)
│ (empty, hidden)        ←──┼── swipeHintText (slides 1–4)
│ (empty, hidden)        ←──┼── footerText (slide 5)
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `slide1Text` | Take a selfie, so we can recognise you. |
| `slide2Text` | Allow access to your photos. They never leave your iPhone. *(Android: "your phone.")* |
| `slide3Text` | Screenshots and private photos are never looked at. |
| `slide4Text` | Your selfie finds the photos of you, on your iPhone. *(Android: "on your phone.")* |
| `slide5Text` | You choose which to use. Only those are sent. |
| `swipeHintText` | *(empty, hidden — under the button on slides 1–4)* |
| `dotLabelText` | Slide {n} of {count} *(read out by screen readers for each dot)* |
| `buttonText` | Continue |
| `footerText` | *(empty, hidden — under the button on the last slide)* |

#### Slide text and photos — `config.libraryIntroPage`

Each slide can have its own text and photos. Name the slide (`slide1` … `slide5`) and give
only what you want to change:

```json
"libraryIntroPage": {
  "slide1": {
    "text": "First, take a selfie. It's what finds the photos of you.",
    "selfie": "https://your-cdn.com/selfie.jpg",
    "yourPhotos":  ["https://your-cdn.com/me-1.jpg", "https://your-cdn.com/me-2.jpg", "https://your-cdn.com/me-3.jpg"],
    "otherPhotos": ["https://your-cdn.com/other-1.jpg", "https://your-cdn.com/other-2.jpg", "https://your-cdn.com/other-3.jpg"]
  },
  "slide2": { "text": "Then allow access to your photos." },
  "slide3": { "text": "Screenshots are never looked at." }
}
```

| Name | What it is |
|---|---|
| `text` | The slide's heading. |
| `selfie` | 1 image link: the selfie, first in the grid. |
| `yourPhotos` | 3 image links: photos of you. They stay until the last slide. |
| `otherPhotos` | 3 image links: other photos. They fade out on the last slides. |

- **Leave anything out and it keeps its default.** Text falls back to `slide<n>Text` above.
- **Photos carry over.** Set them on `slide1` and every slide uses them; set them again only on
  a slide that should look different.
- The two screenshot tiles and where each photo sits in the grid are automatic.
- Image links must start with `https://`, open without a login, and point straight at a
  JPEG, PNG or WebP image. About 400 px wide is enough.
- **Mistakes fall back to the default.** Wrong values (not text, not a link, a list without
  exactly 3 links) are ignored. A link that doesn't load (broken, needs a login, `http://`,
  or a format like HEIC) shows the default photo in its place. Each mistake is logged once
  as a `[GalleryPick]` warning in the console.

---

### `selfiePage`

```
┌───────────────────────────┐
│ (←)                  (?)  │  ? opens a card with subHeadingTitle,
│ ═════════════════════════ │    footerText and permissionText
│ ════════╭─────╮══════════ │  the camera fills the screen; lines
│ ════════│     │══════════ │  open around the face and light up
│ ════════╰─────╯══════════ │  when it fits
│   ( ⛶  Face the camera )←─┼── captionFaceCamera / guide* / captionHoldStill / captionGotIt
└───────────────────────────┘
```

The camera fills the screen, as on the design. There is no button: once the face
has stayed in the frame for about a second and a half, the photo is taken on its
own. The pill says `guidePreparingCaption` while the face guide loads (nothing can
take the photo yet), `captionFaceCamera` until the face is found, the matching
`guide*` hint while it needs moving (closer, farther, to the centre, more light,
whole face), `captionHoldStill` once it fits and `captionGotIt` when the photo is
taken. If the guide cannot start, the pill reads `guideUnavailableCaption` and the
shutter button appears.

`headingTitle` is not shown; it names the screen for screen readers. The round ?
button (`helpLabel`) opens a card with `subHeadingTitle`, `footerText` and
`permissionText`, the empty ones left out. If the face guide cannot start, a round
shutter button (named `buttonText`) appears so the photo can still be taken.

In a dark room the area around the face turns white to light it, and
`guideLowLight` shows until the face fits.

When the host sends a selfie back — no face, more than one person, or not
looking at the camera — the user returns to this screen with the matching
`retake*` text as a notice.

| Name | Current text |
|---|---|
| `headingTitle` | First, a quick selfie. (screen readers only) |
| `subHeadingTitle` | It stays on your phone. It only checks that the photos you pick are of you. |
| `buttonText` | Use this photo (name of the shutter, shown only without the face guide) |
| `captionText` | Position your face in the frame *(accepted, not shown: the pill has its own lines above)* |
| `captionFaceCamera` | Face the camera |
| `captionHoldStill` | Hold still |
| `captionGotIt` | Got it |
| `helpLabel` | Help (the ? button's name and the help card's) |
| `footerText` | Your selfie is used only to find your photos. |
| `permissionText` | Next, your phone will ask about photo access. Allow Full Access so we can find your pictures — nothing leaves your phone until you approve it. |
| `guidePreparingCaption` | Preparing face guide… |
| `guideUnavailableCaption` | Position your face in the frame and look straight at the camera |
| `guidePosition` | Position your whole face inside the oval *(accepted, not shown: the pill reads `captionFaceCamera` then)* |
| `guideLowLight` | Not enough light. Turn towards a lamp or window. |
| `guideCloser` | Move closer |
| `guideFarther` | Move farther away |
| `guideCenter` | Move your face to the center |
| `guideFitWholeFace` | Fit your whole face inside the oval |
| `guidePerfect` | Perfect! Hold still *(accepted, not shown: the pill reads `captionHoldStill` then)* |
| `retakeNoFace` | We couldn’t see a face in that photo. Try again in better light. |
| `retakeSeveralFaces` | Only you should be in the selfie. Try again on your own. |
| `retakeNotFrontal` | Look straight at the camera and try again. |
| `retakeBlurry` | That one came out blurred. Hold still and try again. |

---

### `searchingPage`

| Name | Current text |
|---|---|
| `headingTitle` | Finding your photos. |
| `subHeadingTitle` | We're looking for photos of you. This happens on your phone. |
| `progressPreText` | Looking through your photos… |
| `progressPostText` | (empty) |

The progress line reads `progressPreText 13 of 1567 progressPostText`. The count and
its `of` come from the scan and stay as they are; an empty piece leaves no extra space.

> The footer line comes from `common.keepAppOpenNote` — the picker shows the same line
> while a scan is still running, so it is shared rather than owned by this page.

---

### `pickerPage` — the main screen

```
┌───────────────────────────┐
│ Pick at least 5 photo..←──┼── headingTitle (optional)
│ Albums › People & Pets ←──┼── subHeadingTitle
│ ┌───────────────────────┐ │
│ │Selfie│Front 1/2│Side..│ │  (not editable — see §5)
│ └───────────────────────┘ │
│ ▣ ▣ ▣                     │
│ ▣ ▣ ▣  (your photos)      │
│ [  Load more photos   ]←──┼── loadMoreButtonText / loadingMoreButtonText
│ ───────────────────────── │
│ [   Build my Muse     ]←──┼── buttonText
│ Front and side must... ←──┼── (not editable — see §5)
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `subHeadingTitle` | Albums › People & Pets has all your photos of you in one place. |
| `buttonText` | Build my Muse |
| `takePhotoButtonText` | Take it now |
| `loadMoreButtonText` | Load more photos |
| `loadingMoreButtonText` | Looking… |
| `scanningHeadingTitle` | Looking for photos of you on your iPhone. (Android: *on your phone*; also the heading of a per-type screen that has no photos yet) |
| `scanningSubHeadingTitle` | *(empty, hidden)* |
| `scanningStatusText` | Still looking for more photos of you… |
| `scanningStatusPostText` | (empty) |
| `scanningFinishingText` | Checking the photos found… (replaces the count once every photo is counted and the scan is still finishing) |
| `scanningPreparingText` | Preparing your photo library… (replaces the count line before the first photo is counted) |
| `limitReachedText` | That's as many photos as we can take. |
| `picksChoosingTitle` | Picking for you… |
| `picksTitle` | Picked for you |
| `pickedSubHeadingTitle` | The clearest photos of you we found. Your front and side photos stay; tap the selfie to swap it. |
| `pickedPartialSubHeadingTitle` | We found {found} of {needed}. Still needed: {missing} — take it now, or pick one from the grid. |
| `lockedPickNotice` | We keep this one — it's the clearest {shot} photo we found. |

`pickedSubHeadingTitle` replaces `subHeadingTitle` once the scan has filled
every slot; `pickedPartialSubHeadingTitle`
when it filled only some (`{found}` and `{needed}` are counts, `{missing}` the
shots still needed, such as "1 front, 2 sides"). `lockedPickNotice` is the line
shown when a locked front or side is tapped; `{shot}` is "front" or "side". No
pick is locked in the current build (`LOCK_PRESELECTED_BODY` off), so the line is
not shown; every pick can be unticked.

`loadMoreButtonText` is one label for one idea, get me more photos: behind it
the flow either reopens the system picker or searches further back, and
`loadingMoreButtonText` replaces it while that runs. The two `picks*` titles sit
over the pre-selection row, which is switched off in the current build, so they
are accepted but not shown.

**One extra name, with no fixed default:**

| Name | Behaviour |
|---|---|
| `headingTitle` | Leave it out and the page keeps its current wording, `Pick at least 5 photos of you.`, with the number filled in from the real minimum. Set it and your sentence is shown exactly as written. |

**While the photo search is still running**, this page shows different text — the grid
fills in as matches are found, so the picker appears before the scan has finished. That
is what the three `scanning*` names above are for.

**The three per-type screens** (`PICKER_PER_TYPE`, on in the current build) use these
names instead of `headingTitle` / `subHeadingTitle` / `buttonText`; the rest of the page's
names (the `scanning*` lines, `takePhotoButtonText`, `loadMoreButtonText`,
`limitReachedText`, `lockedPickNotice`) apply to them as well.

| Name | Current text |
|---|---|
| `stepLabel` | {index} of 3 (over the heading; `{index}` is 1, 2 or 3) |
| `nextButtonText` | Next (the same button reads `takePhotoButtonText` + " — " + the type, e.g. *Take it now — front*, while the type is short after the search) |
| `continueButtonText` | Build (the last screen's button; starts the build) |
| `footerText` | Only the photos you select leave your phone. (above the bottom bar) |
| `selfieStepShortHeadingTitle` | One more selfie would help. (heading once the search is done and the type is still short) |
| `frontStepShortHeadingTitle` | One more full length photo would help. |
| `sideStepShortHeadingTitle` | One more side view would help. |
| `selfieStepHeadingTitle` | The clearest selfie is chosen. |
| `selfieStepSubHeadingTitle` | Swap it if another shows your face better. |
| `frontStepHeadingTitle` | Your best full body photos. |
| `frontStepSubHeadingTitle` | Swap any for one in fitted clothes that shows your whole body. |
| `sideStepHeadingTitle` | Check these are you. |
| `sideStepSubHeadingTitle` | Swap any for one that shows your whole body from the side. |
| `searchMoreButtonText` | Load more (full access: iCloud photos the scan left, or six more months) |
| `searchingMoreButtonText` | Searching… |
| `searchMoreNoneSelfieText` | We couldn't find any recent selfies of you. Please take one live. (full access: a "Load more" pass found no selfie; shown on the selfie screen) |
| `searchMoreNoneFrontText` | We couldn't find any recent front-view images of you. Please take them live. (same, on the front screen) |
| `searchMoreNoneSideText` | We couldn't find any recent side-view images of you. Please take them live. (same, on the side screen) |
| `addMenuLabel` | Add a photo (the plus menu's screen-reader name) |
| `addMenuAddPhotos` | Choose from camera roll (the plus menu's add row with limited access; with full access the row reads `searchMoreButtonText`) |
| `addMenuTakePhoto` | Take it now |

**Accepted but not shown** in the current build: `headingTitle`, `subHeadingTitle`,
`buttonText` and `takePhotoButtonText` (the one-grid picker), the `scanning*` names (the
ring carries the scan), and `picksChoosingTitle`, `picksTitle`, `pickedSubHeadingTitle`,
`pickedPartialSubHeadingTitle`, `lockedPickNotice` (the picks row and locked picks are
off). See §5.

---

### `photoTypeGuidePage` — a photo type the search did not find

Named `typeGuidePage` before 1.3.42; that name is still read as this group.

Shown in place of one of the three per-type screens once the search has ended with no
photo of that type: a good and a bad example photo (the bad one grey, with a cross), and a
button that opens the camera for that type. The sub-heading and the line under the photos
are optional: left empty (the default) they are not shown.

```
┌───────────────────────────┐
│ Choose a photo of you  ←──┼── sideHeadingTitle
│ from the side, head..     │
│ (sub-heading)          ←──┼── sideSubHeadingTitle (empty: hidden)
│ ┌────────┐  ┌────────┐    │
│ │     ✓  │  │     ✕  │    │  (example photos — not editable, see §5)
│ └────────┘  └────────┘    │
│ (line)                 ←──┼── sideLineText (empty: hidden)
│                           │
│ [        Next         ]←──┼── sideButtonText
│ (empty, hidden)        ←──┼── footerText
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `selfieHeadingTitle` | Choose a selfie where it's just you and your face is clear. |
| `selfieSubHeadingTitle` | *(empty, hidden)* |
| `selfieLineText` | *(empty, hidden)* |
| `selfieButtonText` | Next |
| `frontHeadingTitle` | Choose a full length photo of you facing the camera, in fitted clothes. |
| `frontSubHeadingTitle` | *(empty, hidden)* |
| `frontLineText` | *(empty, hidden)* |
| `frontButtonText` | Next |
| `sideHeadingTitle` | Choose a photo of you from the side, head to toe. |
| `sideSubHeadingTitle` | *(empty, hidden)* |
| `sideLineText` | *(empty, hidden)* |
| `sideButtonText` | Next |
| `footerText` | *(empty, hidden — under the button; set text to show it)* |

The table above is the guide with **limited** photo access. With **full** access the same
group carries this screen instead: a heading with an (i) button, two loading boxes, and the
picker's bottom bar. The (i) opens a card just under it with that type's example photos and tips; a tap
outside it closes it.

```
┌───────────────────────────┐
│ We couldn't find side  ←──┼── sideNotFoundHeadingTitle
│ images of you. (i)     ←──┼── (i): tipsButtonLabel, read out
│ Load more images by... ←──┼── notFoundSubHeadingTitle
│ ┌────────┐  ┌────────┐    │
│ │ ░░░░░░ │  │ ░░░░░░ │    │  (loading boxes)
│ └────────┘  └────────┘    │
│ (◔ 67%) (+) [  Build  ]   │
└───────────────────────────┘
  card under (i):  From the side ←── sideTipsTitle
           [✓ photo] [✕ photo]
           • Side on       ←── sideTip1 … sideTip4 (empty: left out)
```

| Name | Current text |
|---|---|
| `selfieNotFoundHeadingTitle` | We couldn't find selfies of you. |
| `frontNotFoundHeadingTitle` | We couldn't find full length images of you. |
| `sideNotFoundHeadingTitle` | We couldn't find side images of you. |
| `notFoundSubHeadingTitle` | Load more images by tapping the + button below or take one live. |
| `tipsButtonLabel` | Photo tips *(read out only)* |
| `selfieTipsTitle` | Selfie |
| `selfieTip1`–`selfieTip4` | Just you · Full face visible, nothing covering it · Good light · Looking at the camera |
| `frontTipsTitle` | Facing the camera |
| `frontTip1`–`frontTip4` | Full length, feet in image · Fitted clothes, nothing baggy · Nothing in front of you · Just you |
| `sideTipsTitle` | From the side |
| `sideTip1`–`sideTip4` | Side on · Full length, feet in shot · Fitted clothes, nothing baggy · *(empty)* |

#### Screen text and photos — `config.photoTypeGuidePage`

Each of the three guide screens can have its own text and example photos. Name the screen
(`selfie`, `front` or `side`) and give only what you want to change:

```json
"photoTypeGuidePage": {
  "selfie": {
    "title": "Choose a selfie where it's just you and your face is clear.",
    "buttonText": "Next",
    "goodPhoto": "https://your-cdn.com/guide/selfie-good.jpg",
    "badPhoto": "https://your-cdn.com/guide/selfie-bad.jpg"
  },
  "front": { "goodPhoto": "https://your-cdn.com/guide/front-good.jpg" },
  "side":  { "title": "Choose a photo of you from the side, head to toe." }
}
```

| Name | What it is |
|---|---|
| `title` | The heading. |
| `subtitle` | A line under the heading. Empty by default (hidden). |
| `buttonText` | The main button. |
| `goodPhoto` | 1 image link: the photo to aim for (with a tick). |
| `badPhoto` | 1 image link: the photo to avoid (with a cross, shown grey). |

- **Leave anything out and it keeps its default.** Text falls back to the names above
  (`selfieHeadingTitle` and so on).
- Image links must start with `https://`, open without a login, and point straight at a
  JPEG, PNG or WebP image. About 600 px tall is enough; photos are shown 4:5, filled from the top.
- **Mistakes fall back to the default.** Wrong values (not text, not a link, a list without
  exactly 3 links) are ignored. A link that doesn't load (broken, needs a login, `http://`,
  or a format like HEIC) shows the default photo in its place. Each mistake is logged once
  as a `[GalleryPick]` warning in the console.

With the camera allowance used up (twelve shots a run) the button is disabled and the
footer shows `pickerPage.limitReachedText`. With limited photo access a *Load more photos*
button (`pickerPage.loadMoreButtonText`) sits under the main one.

---

### `topUpCameraPage` — the "Take it now" camera

Named `topUpPage` before 1.3.42; that name is still read as this group.

Reached from the picker's **Take it now** button. The camera stays open between
shots: a good shot fills its marker in the row above the preview and the heading
moves to the next angle; with every angle covered the page returns to the picker
by itself. `{shot}` is replaced with the angle's name ("front", "side", "selfie").

| Name | Current text |
|---|---|
| `subHeadingTitle` | Prop your phone up and stand back so we can see your feet. |
| `subHeadingTitleSelfie` | Hold the phone up and look at the camera. |
| `buttonText` | Take photo |
| `countingButtonText` | Get into position… *(while a full-length shot counts down)* |
| `checkingButton` | Checking… *(while the phone checks the shot just taken)* |
| `gotOneHeading` | Got a {shot}. One more {shot}. *(after a good shot, same angle still short)* |
| `nextHeading` | Now a {shot} photo. *(after a good shot, next angle)* |

**Names with no fixed default** (leave them out and nothing changes):

| Name | Behaviour |
|---|---|
| `headingTitle` | Leave it out and the page keeps its current wording, `One more — a side photo.`, naming the angle it needs. Set it and your sentence is shown exactly as written, for every angle. |
| `selfieHeadingTitle` / `frontHeadingTitle` / `sideHeadingTitle` | The opening heading for that type only, before any shot lands. `headingTitle` wins over them when set. After a good shot the heading is `gotOneHeading` or `nextHeading` as before. |
| `selfieButtonText` / `frontButtonText` / `sideButtonText` | The button for that type only. Unset, `buttonText`. |

> Two subheadings because a selfie needs different instructions from a full-length shot.
> The heading and the button are shared unless the per-type names are set.

---

### `buildingPage`

| Name | Current text |
|---|---|
| `headingTitle` | Creating your Muse. |
| `subHeadingTitle` | A measurement-accurate twin of you, built from these photos. Keep the app open while your photos upload. |

---

### `previewPage`

```
┌───────────────────────────┐
│ ┌───────────────────────┐ │
│ │   (your Muse image)   │ │
│ │ ┌───────────────────┐ │ │
│ │ │Your Muse is ready.┼─┼─┼── headingTitle
│ │ │Discover what you..┼─┼─┼── subHeadingTitle
│ │ └───────────────────┘ │ │
│ └───────────────────────┘ │
│ [       Done        ]  ←──┼── buttonText
└───────────────────────────┘
```

| Name | Current text |
|---|---|
| `headingTitle` | Your Muse is ready. |
| `subHeadingTitle` | Discover what you love by adding from trending or pasting a product link |
| `buttonText` | Done |

---

### `failedPage`

Two different problems share this page.

| Name | Current text |
|---|---|
| `pausedHeadingTitle` | Paused. |
| `pausedSubHeadingTitle` | Upload interrupted. We'll pick up where it stopped. |
| `unusableText` | Some photos wouldn't load. Picking different ones usually helps. |
| `failedHeadingTitle` | We couldn't finish. |
| `failedSubHeadingTitle` | Something went wrong building your Muse. Your photos are safe. |
| `resumedSubHeadingTitle` | We couldn't finish your Muse. Let's start again from your selfie. |
| `resumedButtonText` | Start over |

The first three cover **photos that wouldn't upload** — `pausedSubHeadingTitle` on the
first failure, `unusableText` after a retry has also failed. The last two replace the
muse-failure line and button when the build had been resumed after a page reload: its
photos are gone with the reload, so the button starts the flow over.

The last two cover **a Muse build that failed**.

The `common.notUploadedNote` line under the button appears only for photos that
wouldn't upload. A failed Muse build has already uploaded every photo, so that
case shows no footnote.

> ⚠️ **`failedSubHeadingTitle` almost never appears.** When a build fails, the backend's
> own error sentence is shown **verbatim** in its place, and every failure path in the
> code supplies one. Treat it as a safety net, not as copy worth tuning. The backend's
> sentence cannot be configured from here — see §5.

---

### `libraryBlockedPage`

Shown whenever someone refuses photo-library access: a heading, three numbered
step cards with a drawn copy of the phone's Settings, *Open Settings*, and a
footer line. `{appName}` is replaced with `config.appName` (default "this app").
The labels inside the drawn Settings page (Photos, None, Full Access) are fixed.

On an Android host (`config.platform`, or the bridge the page finds) the three
steps default to Android's words and the drawing shows Android's permission
screens, with *Try again* beside *Open Settings*. An override you send wins on
both platforms.

| Name | Current text | Android default |
|---|---|---|
| `headingTitle` | Allow photo access. | same |
| `step1Text` | Search for {appName} in Settings. | Open Settings › Apps › {appName} › Permissions. |
| `step2Text` | Tap Photos. | Tap Photos and videos. |
| `step3Text` | Choose Full Access. | Choose Allow all, then come back. |
| `footerText` | The search runs on your phone. Nothing leaves it until you approve it. | same |
| `subHeadingTitle` | Allow photo library access in your device settings, then try again. *(older screen only, `PERMISSION_GUIDES = false`)* |
| `bodyText` | Swan needs access to your photo library to find pictures of you. Nothing is uploaded — the matching happens on your phone. *(older screen only)* |

---

### `cameraBlockedPage`

Replaces the camera screen when the camera will not open. Same step-guide layout
as `libraryBlockedPage`; the heading follows the reason. Denied and unknown show
the two steps, the drawn Settings page and *Open Settings*; busy shows one step
and *Try again*. `{appName}` is replaced with `config.appName`. On Android the
two steps default to Android's words, as for `libraryBlockedPage`.

| Name | Current text | Android default |
|---|---|---|
| `headingTitle` | Turn on camera access. | same |
| `step1Text` | Search for {appName} in Settings. | Open Settings › Apps › {appName} › Permissions. |
| `step2Text` | Turn on Camera. | Tap Camera and allow it, then come back. |
| `busyHeadingTitle` | The camera is busy. |
| `busyStepText` | Close the app that is using the camera, then come back. |
| `unknownHeadingTitle` | We couldn't open the camera. |
| `deniedText` | Camera access is off for this app. *(older in-frame box only, `PERMISSION_GUIDES = false`)* |
| `busyText` | The camera is in use by another app. Close it, then try again. *(older box only)* |
| `unknownText` | We couldn't open the camera. *(older box only)* |

---

## 5. What stays in the code

The flow holds about 145 strings. 92 are configurable; the rest stay put, each for a
reason. Nothing here is an oversight — ask and any row can be opened up later.

| What stays | Example | Why |
|---|---|---|
| Structural labels & live values | `cm` · `ft, in` · `Front 1/2` · `Looking through your photos… 12 of 340` · the countdown `6` | Layout-sensitive or generated at runtime, not brand copy |
| Capture step labels & captions | `Front` · `Head to toe, facing the camera` | Tied to the shot keys the flow scores against |
| Wrong-shot notices | `That looks like a side. We need a front.` | Assembled from the capture step labels above |
| Screen-reader labels | `Photo 3` · `Go back` · `Camera preview` | Not visible text |
| The one-line notices | `Skipped that one. Try another one.` · `We couldn't see a face in that photo.` | 12 transient messages, out of scope for v1 — §7.8 decision 2 |
| Picker hint lines | `Checking that photo…` · `Front and side must be full length.` · `Pick 5 photos for your Muse.` | They explain **why a button is disabled** — wording that contradicts the rule it describes is worse than none |
| Height out-of-range line | `Muse works between 152 and 213 cm…` | Same reason: it states a hard limit |
| **The backend's failure message** | whatever the service returns | A runtime value shown verbatim. There is nothing to configure |
| Its four fallback sentences | `We couldn't build your Muse…` | Which one appears depends on backend behaviour, so wording you set would surface unpredictably or never |
| Upload-failed / photos-failed | `We couldn't send your photos…` | **Never rendered.** Handed to your `onError` callback — your app decides what to show |
| — | — | — |
| Accepted, not shown | `landingPage` · `capturePage` · `pickerPage.headingTitle`, `subHeadingTitle`, `buttonText`, `takePhotoButtonText`, `scanning*`, `picks*`, `picked*`, `lockedPickNotice` | Their screens are behind switches that are off (`SHOW_LANDING`, `PICKER_PER_TYPE`, `RING_SCAN_PROGRESS`, `PICKS_ROW_ENABLED`, `LOCK_PRESELECTED_BODY`). Still read, so an older config does not warn |
| *(Not excluded, but special:)* `pickerPage.headingTitle` and `topUpCameraPage.headingTitle` | `Pick at least 5 photos of you.` · `One more — a side photo.` | These two are **generated** — they name a count and an angle. Leave them out and that behaviour is untouched; set them and you get a fixed sentence. See §7.3 |
| Confirmed-selection screen | `Your photos are selected.` · `Edit selection` | **Unreachable.** `setPhase("complete")` is never called — §7.8 decision 3 |

---

## 6. Full starter config

Copy it, delete the lines you don't want to change, keep the rest.
Every value below is verified against the code as it stands today.

`pickerPage.headingTitle`, `topUpCameraPage.headingTitle` and the per-type camera names
are **deliberately not listed** — they have no fixed default. Add one only if you want to
replace a generated sentence with your own. See §4. Names that are accepted but not shown
(§5) are left out too.

```json
{
  "content": {
    "galleryPick": {
      "common": {
        "poweredBy": "",
        "privacyNote": "Nothing leaves your phone until you approve it.",
        "notUploadedNote": "Your photos haven't been uploaded.",
        "keepAppOpenNote": "Keep the app open while this runs.",
        "tryAgainButton": "Try again",
        "retryButton": "Retry",
        "openSettingsButton": "Open Settings",
        "cameraStartingButton": "Starting camera…",
        "switchCameraText": "Switch camera"
      },
      "introPage": {
        "headingTitle": "Create your Muse.",
        "subHeadingTitle": "Take a selfie and pick a few photos. We measure you and build your twin, so you can see anything in your size, on you.",
        "buttonText": "Start",
        "footerText": "About a minute. Nothing leaves your phone until you approve it."
      },
      "genderPage": {
        "headingTitle": "Where do you shop?",
        "subHeadingTitle": "It sets the body we build your Muse from.",
        "womensButton": "Womenswear",
        "mensButton": "Menswear",
        "buttonText": "Continue"
      },
      "heightPage": {
        "headingTitle": "How tall are you?",
        "subHeadingTitle": "",
        "buttonText": "Continue"
      },
      "selfiePage": {
        "headingTitle": "First, a quick selfie.",
        "subHeadingTitle": "It stays on your phone. It only checks that the photos you pick are of you.",
        "buttonText": "Use this photo",
        "captionText": "Position your face in the frame",
        "footerText": "Your selfie is used only to find your photos.",
        "permissionText": "Next, your phone will ask about photo access. Allow Full Access so we can find your pictures — nothing leaves your phone until you approve it.",
        "guidePreparingCaption": "Preparing face guide…",
        "guideUnavailableCaption": "Position your face in the frame and look straight at the camera",
        "guidePosition": "Position your whole face inside the oval",
        "guideLowLight": "Not enough light. Turn towards a lamp or window.",
        "guideCloser": "Move closer",
        "guideFarther": "Move farther away",
        "guideCenter": "Move your face to the center",
        "guideFitWholeFace": "Fit your whole face inside the oval",
        "guidePerfect": "Perfect! Hold still",
        "retakeNoFace": "We couldn’t see a face in that photo. Try again in better light.",
        "retakeSeveralFaces": "Only you should be in the selfie. Try again on your own.",
        "retakeNotFrontal": "Look straight at the camera and try again.",
        "retakeBlurry": "That one came out blurred. Hold still and try again."
      },
      "searchingPage": {
        "headingTitle": "Finding your photos.",
        "subHeadingTitle": "We're looking for photos of you. This happens on your phone.",
        "progressPreText": "Looking through your photos…",
        "progressPostText": ""
      },
      "pickerPage": {
        "loadMoreButtonText": "Load more photos",
        "loadingMoreButtonText": "Looking…",
        "searchMoreButtonText": "Load more",
        "searchingMoreButtonText": "Searching…",
        "searchMoreNoneSelfieText": "We couldn't find any recent selfies of you. Please take one live.",
        "searchMoreNoneFrontText": "We couldn't find any recent front-view images of you. Please take them live.",
        "searchMoreNoneSideText": "We couldn't find any recent side-view images of you. Please take them live.",
        "addMenuLabel": "Add a photo",
        "addMenuAddPhotos": "Choose from camera roll",
        "addMenuTakePhoto": "Take it now",
        "limitReachedText": "That's as many photos as we can take.",
        "stepLabel": "{index} of 3",
        "nextButtonText": "Next",
        "continueButtonText": "Build",
        "footerText": "Only the photos you select leave your phone.",
        "selfieStepShortHeadingTitle": "One more selfie would help.",
        "frontStepShortHeadingTitle": "One more full length photo would help.",
        "sideStepShortHeadingTitle": "One more side view would help.",
        "selfieStepHeadingTitle": "The clearest selfie is chosen.",
        "selfieStepSubHeadingTitle": "Swap it if another shows your face better.",
        "frontStepHeadingTitle": "Your best full body photos.",
        "frontStepSubHeadingTitle": "Swap any for one in fitted clothes that shows your whole body.",
        "sideStepHeadingTitle": "Check these are you.",
        "sideStepSubHeadingTitle": "Swap any for one that shows your whole body from the side."
      },
      "topUpCameraPage": {
        "subHeadingTitle": "Prop your phone up and stand back so we can see your feet.",
        "subHeadingTitleSelfie": "Hold the phone up and look at the camera.",
        "buttonText": "Take photo",
        "countingButtonText": "Get into position…",
        "checkingButton": "Checking…",
        "gotOneHeading": "Got a {shot}. One more {shot}.",
        "nextHeading": "Now a {shot} photo."
      },
      "buildingPage": {
        "headingTitle": "Creating your Muse.",
        "subHeadingTitle": "A measurement-accurate twin of you, built from these photos. Keep the app open while your photos upload."
      },
      "previewPage": {
        "headingTitle": "Your Muse is ready.",
        "subHeadingTitle": "Discover what you love by adding from trending or pasting a product link",
        "buttonText": "Done"
      },
      "failedPage": {
        "pausedHeadingTitle": "Paused.",
        "pausedSubHeadingTitle": "Upload interrupted. We'll pick up where it stopped.",
        "unusableText": "Some photos wouldn't load. Picking different ones usually helps.",
        "failedHeadingTitle": "We couldn't finish.",
        "failedSubHeadingTitle": "Something went wrong building your Muse. Your photos are safe."
      },
      "libraryBlockedPage": {
        "headingTitle": "Allow photo access.",
        "step1Text": "Search for {appName} in Settings.",
        "step2Text": "Tap Photos.",
        "step3Text": "Choose Full Access.",
        "footerText": "The search runs on your phone. Nothing leaves it until you approve it."
      },
      "cameraBlockedPage": {
        "headingTitle": "Turn on camera access.",
        "step1Text": "Search for {appName} in Settings.",
        "step2Text": "Turn on Camera.",
        "busyHeadingTitle": "The camera is busy.",
        "busyStepText": "Close the app that is using the camera, then come back.",
        "unknownHeadingTitle": "We couldn't open the camera."
      }
    }
  }
}
```

---

## 7. Implementation notes (engineers)

### 7.1 Shape

```ts
export interface Config {
  style?: StyleConfig;               // unchanged
  logo?: string;                     // unchanged
  loader?: string;                   // unchanged
  language?: PreferredLanguageType;  // unchanged
  appName?: string;                  // unchanged
  content?: ContentConfig;           // NEW, optional
}

export interface ContentConfig {
  galleryPick?: GalleryCopyOverrides;   // later: onboarding?, faceScan?, …
}

export type GalleryCopy = typeof GALLERY_COPY_DEFAULTS;
export type GalleryCopyOverrides = {
  [P in keyof GalleryCopy]?: Partial<GalleryCopy[P]>;
};
```

Two levels deep, no deeper. Every top-level value is an object — there are no bare
strings at the root, which is what lets the resolver stay this small:

```ts
const resolveGalleryCopy = (o?: GalleryCopyOverrides): GalleryCopy =>
  Object.fromEntries(
    Object.entries(GALLERY_COPY_DEFAULTS).map(([page, keys]) => [
      page,
      { ...keys, ...(o?.[page] ?? {}) },
    ]),
  ) as GalleryCopy;
```

Sending `pickerPage: { buttonText: "…" }` keeps the other eight `pickerPage` values.

### 7.2 Where the text is today

| Source | In code | Becomes configurable |
|---|---|---|
| `COPY` in `galleryConstants.ts` | 64 keys / 87 refs / 15 files | **36** |
| Hardcoded in JSX | ~51 strings / 11 components | **20** |
| Inside `SHOT_TYPES` / `COVERAGE` | 9 strings | 0 — staying put, see §5 |

The 28 `COPY` keys left behind: 12 notices, 5 picker hints, 4 backend fallbacks,
3 never rendered (`cameraBlocked`, `captureRetake`, `previewBody`), 2 that only reach
`onError`, 1 height range, 1 unreachable (`selectionDone`).

`COPY` is imported only from inside `galleryPick/`, which is what keeps this contained.

### 7.3 The two headings with no fixed default

Every configurable value is a literal string, with two exceptions. These are **generated**
today and stay that way unless a host overrides them:

| Key | Generated by |
|---|---|
| `pickerPage.headingTitle` | `` `Pick at least ${MIN_SELECTION} photos of you.` `` |
| `topUpCameraPage.headingTitle` | `` `One more — a ${label.toLowerCase()} photo.` `` (per type: `selfieHeadingTitle`, `frontHeadingTitle`, `sideHeadingTitle`; the button likewise `selfieButtonText` …, falling back to `buttonText`) |

They carry **no entry in `GALLERY_COPY_DEFAULTS`**. The call site keeps its existing
expression as the fallback:

```tsx
const heading = copy.pickerPage.headingTitle
  ?? `Pick at least ${minSelection} photos of you.`;
```

Two consequences worth stating:

- **No interpolation helper is needed anywhere.** Every value a host can write is literal,
  so there is no `fmt()`, no `{token}` syntax, and nothing for a config author to learn.
- **The count and the angle stay correct by default.** A host that says nothing keeps
  today's behaviour exactly; a host that sets a sentence accepts that it is fixed for
  every count and every angle. That is their choice to make, not a silent regression.

Type them as optional so the distinction is visible:

```ts
pickerPage: { headingTitle?: string; /* …the other eight are required */ }
```

### 7.4 Wiring, and one constraint worth knowing

```tsx
const copy = useMemo(() => resolveGalleryCopy(config?.content?.galleryPick), [config]);
const state = useGalleryPick({ copy, … });
return <GalleryCopyProvider value={copy}>…</GalleryCopyProvider>;
```

| Consumer | How it gets copy | Why |
|---|---|---|
| Screen components | `useCopy()` from context | — |
| `useGalleryPick.ts` | explicit `copy` option | `GalleryPick` renders the provider **and** calls this hook in the same component, so the provider isn't mounted when the hook runs. Context is not available; passing it explicitly is the only correct option |
| `museSocket.ts` | a `fallbackMessage` argument | Plain module, not React |

Only a handful of the hook's 24 `COPY` references are in scope (the notices stay in code),
so most of them keep importing `COPY` directly.

### 7.5 Phases

| Phase | What | Risk |
|---|---|---|
| 0 | `galleryCopy.ts` defaults + `resolveGalleryCopy` + `GalleryCopyContext` + `Config.content` type | None — nothing consumes it |
| 1 | Move 36 of the 64 `COPY` keys into their page groups; update those call sites | Low, mechanical, type-checked |
| 2 | Lift the 20 in-scope hardcoded JSX strings | Low |
| 3 | Dev warning for unknown names, JSON schema, ReadMe section | None |

Roughly **2.5 days**. Phases 0+1 are shippable alone.

Phase 1 is a bigger diff than a flat key map would be, because each call site gains a page
prefix (`copy.pickerPage.buttonText` rather than `copy.buildMuse`). That cost is accepted
deliberately: the config is read and edited far more often than the call sites are.

### 7.6 Why nothing else breaks

1. `content` is a **new optional field** — existing `Config` objects stay valid.
2. `COPY` is imported **only** inside `galleryPick/`.
3. `useLocalConfig` is extended, not restructured — the `style` merge is untouched.
4. No other component reads `config.content`.
5. With no `content` sent, every screen renders **byte-identical** text to today — the two
   generated headings included, because they keep their existing expressions (§7.3).

### 7.7 Test checklist

- [ ] No config → every screen byte-identical to today, with no exceptions
- [ ] One name inside a page → only that one changes; the page's others survive
- [ ] `""` → renders nothing, does not fall back
- [ ] Unknown page or name → ignored, warns in dev, silent in production
- [ ] A Muse build failure carrying a server message → the server's sentence shows, not `failedSubHeadingTitle`
- [ ] Refuse photo access → `libraryBlockedPage` overrides take effect
- [ ] Omit `pickerPage.headingTitle` → the count still tracks `MIN_SELECTION`; set it → the fixed sentence shows
- [ ] Omit `topUpCameraPage.headingTitle` → the angle is still named; set it → the fixed sentence shows for every angle
- [ ] Same override works through the native `RENDER_COMPONENT` JSON
- [ ] `Onboarding`, `FaceScan`, `BodyScan`, `FocalLength`, `Educational` unchanged

### 7.8 Open decisions

| # | Question | Recommendation |
|---|---|---|
| 1 | The 12 one-line notices are excluded. Right call? | **Yes for v1**, but they are the most likely follow-up — they are ordinary sentences, not structural |
| 2 | The unreachable `complete` phase | **Separate cleanup ticket.** `setPhase("complete")` is never called, so the phase, its branch in `GalleryPick.tsx`, the `complete` prop on `GalleryPhotoPicker` and `actions.edit` are all dead |
| 3 | 3 `COPY` keys defined but never rendered | **Delete in phase 1** — don't leave dead names behind |
| 4 | Should `content` accept a remote URL? | **No** — fetch it yourself and pass the object |

---

## 8. FAQ

**Do I have to send everything?**
No. Send one page, one name — whatever you're changing.

**What if I get a name wrong?**
It's ignored and you see the default. TypeScript users get a compile error; everyone else
gets a dev-console warning, and a JSON schema will ship for CI validation.

**Can I hide a line?** Send `""`.

**Does this change colours or fonts?** No — that's `config.style`, unchanged.

**Does this translate the flow?**
No. Translations are the built-in dictionary (7 languages). This is about *what your brand
calls things*, in whatever language you write. When gallery strings are translated later,
your override still wins, and nothing you write today needs changing.

**Will this affect other components?** No — see §7.6.

**Different text per brand?**
One JSON file per brand in your repo, validated in CI, passed as
`config.content.galleryPick`. Copy changes ship without a package release.
