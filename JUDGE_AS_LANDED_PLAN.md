# Judge iCloud photos as they land — plan

Status: proposed, 16 December 2026. Not started. iOS only.

## Why

A library that is almost all iCloud-only (one tester: 9,364 of 9,799 photos) spends
the local pass reading thumbnails, parks every finished download until that pass
ends, then judges them all in one go. Measured on that phone: 160 downloads parked,
memory at 1.4 to 1.8 GB against 0.5 to 1.0 GB on healthy runs, and the judging
step running at about 8 seconds a photo instead of under one. Three passes took
5.6, 7 and 16.5 minutes.

## What changes

1. **The judge thread takes landed downloads between local photos.** The local
   pass is one loop on one thread, because the face and body models must not be
   called from two threads. That stays. After each local photo the loop looks at
   a "landed" list; any download that has finished is judged right there, then
   the loop moves to the next local photo. Nothing waits for the end of the pass.
2. **The end of the scan only waits for what is still in flight.** The wait after
   the local pass keeps its 30 s base and 90 s hard stop, but by then most
   downloads were judged already, so it is usually short.
3. **Downloads are released as soon as they are judged.** The JPEG kept for a
   parked download is freed on judging, so the parked set never grows past what
   lands between two local photos.
4. **Time-based download window on Wi-Fi** (second switch, can ship later).
   Today 200 downloads start per pass whatever the link. With judging as they
   land, memory no longer limits this, so on Wi-Fi the scan keeps starting
   downloads while the local pass runs and stops starting new ones when it ends.
   Mobile data keeps the 200 cap. The slow-link stop still applies to both.

## Switches

- `cloudJudgeWhileScanning = true`: changes 1 to 3. Off restores today's park-then-judge.
- `cloudWindowByTime = true`: change 4. Off keeps the 200 cap on Wi-Fi.

Both in `ViewController.swift` (sample), `GallerySettings.swift` (SDK).

## Where

`LibraryScan.swift` only, plus the two switches.

- The pool worker that downloads full copies appends the finished job to a
  locked `landed` list instead of only leaving its group.
- `localPass()` drains `landed` after each `examine`, inside the same
  autoreleasepool, calling the same code the iCloud pass uses today for an
  arrived job (the block from "if let data = job.data" to "examine").
- `cloudPass()` skips jobs already judged (a flag on the job) and keeps its wait
  for the rest.
- Progress: `done` already counts `cloudSettled`; a job judged early counts
  there at once. The bar moves sooner, nothing else changes for the page.
- Report: `cloudJudgedEarly` in `summary`, and `pass: "cloud-early"` on those
  trail entries, so the effect is visible per scan.

## What does not change

- The small-copy-first download, the type pool (sides first, fronts last), the
  200 cap on mobile data, replay of last scan's matches, the scan store.
- The page. No message changes.

## Risks and how they are handled

- **Two threads on the models.** Judging stays on the local pass thread; the
  pool worker only downloads. Same rule as today.
- **Order of matches on screen.** Matches already stream in as found; an iCloud
  photo may now appear earlier, between local ones. The page sorts its own
  grid, so no change.
- **Local pass gets slower per photo.** Judging a landed download between two
  local photos costs the same time it costs today at the end; the total work is
  the same, only spread out. On a library that is mostly local, downloads are
  few and the loop is unchanged.
- **Switch off path.** With `cloudJudgeWhileScanning` off the `landed` list is
  never read and the iCloud pass judges everything as today.

## Verification

- The tester's phone (9,800 photos, 96 % iCloud, Wi-Fi): one pass, then
  Search more. Expect `cloudJudgedEarly` near `cloudDownloaded`, `cloudJudgeMs`
  after the wait near zero, memory peak under 1 GB, pass time about the local
  pass plus a short wait.
- A mostly local library (dec2614, 2,808 photos): no change in matches or time;
  compare with the scan compare tool, expect 0 verdict moves.
- Mobile data (dec2613 pattern): cap still 200, slow-link stop still fires.
- Switches off: reports byte-for-byte like today's apart from the new fields.

## Order

1. Change 1 to 3 behind `cloudJudgeWhileScanning`, sample repo first, mirrored
   to native-samples and the SDK in the same step.
2. Tester run and compare.
3. Change 4 behind `cloudWindowByTime`, same mirroring.
