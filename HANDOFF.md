 # FinalTake image pipeline: handoff notes

For integrating the image pipeline into the FinalTake iPhone app. The part to integrate is the **FinalTakeCore** library.

> **Updated 28 December 2026 for the app.** The app calls only `FinalTakeEngine` (see [Use from the app](#use-from-the-app)); it runs the steps below. `finaltake_lite_spec_v1.2.md` decides app behavior. The changes made to the engine are listed under [Changes since the original handoff](#changes-since-the-original-handoff).

## Use from the app

```swift
import FinalTakeCore

let inputs = try photos.map { try FinalTakeInput(id: $0.id, imageData: $0.data) }   // upright, at most 4096 px
let output = try await FinalTakeEngine().generate(from: inputs) { fraction in /* 0...1, off the main thread */ }
// output.image, output.baseImageID, output.outcome, output.improvedFaceCount, output.unimprovedFaceCount
```

It runs off the main thread, stops when the surrounding `Task` is cancelled, and throws only `FinalTakeError`.

## What FinalTakeCore does

Given several photos of the same people taken at about the same moment, it returns one photo where everyone looks their best, using each person's real face from another shot (never generated faces), or leaves the photo untouched when no edit is needed.

| Step | API | Notes |
|---|---|---|
| Load | `SessionLoader.load(dataset:maxDimension:)` | Reads a folder; applies EXIF orientation. In the app you'll build `SessionPhoto`s from PhotoKit images instead (see below). |
| Detect faces | `FaceDetector.detectAll(photos, tiles:)` | Vision landmarks, yaw/pitch/roll, capture quality. `tiles: 3` also searches a 3×3 grid of crops; needed for small or distant faces (Vision downsizes internally). |
| Score faces | `FaceScorer.score(faces:thresholds:)` | Eye openness, head pose, gaze, quality → `FaceScore` with status and plain-language reasons. |
| Match people | `PersonMatcher.match(photos:faces:scores:)` | Same person across photos; robust to crops/zooms. |
| Choose base | `BaseSelector.choose(photos:faces:scores:people:)` | Everyone present, fewest fixes, best total score; ignores one-photo strays (3+ photos). |
| Swap + judge | `FinalTakeBuilder.build(..., judge: true)` | Inner-face swaps from the best eligible donor; each swap re-checked; failing swaps undone; returns `FinalTakeResult` with `image` and a user-facing `note`. |
| One-off swap | `InnerFaceSwapper.swap(target:targetFace:source:sourceFace:settings:)` | Used by the above; also handy for a manual "pick a face" override in the UI. |

All tunable values live in `Thresholds` (Codable; missing keys fall back to defaults). `thresholds.json` in this folder holds the current values.

## Running the steps yourself (tools and experiments)

```swift
import FinalTakeCore

let t = Thresholds()                                  // or decode from bundled JSON
let faces  = try FaceDetector.detectAll(photos, tiles: t.detectionTiles)
let scores = FaceScorer.score(faces: faces, thresholds: t)
let people = try PersonMatcher.match(photos: photos, faces: faces, scores: scores)
guard let decision = BaseSelector.choose(photos: photos, faces: faces, scores: scores, people: people) else { return }
let result = try FinalTakeBuilder.build(photos: photos, faces: faces, scores: scores, people: people,
                                        decision: decision, thresholds: t, judge: true)
// result.image: CGImage to show/save;  result.note: text for the user;  result.unfixed: who couldn't be improved
```

Run this off the main thread: a 4-photo session takes about 1–2 s on an M2 Mac at full resolution (detection is the largest part); expect more on a phone.

## Expression and smile handling (for the app)

- **Smile score** (`FaceScore.smile`, 0–1): mouth-landmark geometry (corner lift, mouth width, opening) plus Core Image's `CIDetector` smile flag. It is blended into `FaceScore.score` by `smileWeight` and never changes `acceptable`.
- **Smile upgrades** (`preferSmiles`): after fixes, acceptable faces can be replaced by a clearly better smile (`minSmileGain`). Every upgrade goes through the judge; `SwapRecord.kind` is `"smile"` and the summary note says "Used a better smile for P2".
- **User-facing setting, recommended:** one toggle, "Prefer smiling photos", that sets both `preferSmiles` and `smileWeight` (off = `false` and `0`, i.e. no smile preference). Default on is reasonable for a US launch; let users change it rather than guessing from region. A third option, "prefer neutral expressions", would be a negative `smileWeight`.
- **Expression-aware swaps:** alignment uses brows, eyes and nose only. When the smile changes clearly (`minSmileGain`), the builder sets `swap.maskExpand = expressionMaskExpand` and `swap.includeChin = true`, so cheeks and chin travel with the mouth. Same-expression swaps keep the tight mask.
- **Judge limits** to tune on real photos: `maxEdgeMismatch` 40 (clean swaps measured 7–35 so far; it was 35 until a smile swap measured 35.1 on an iPhone and was rejected), `maxAlignmentError` 0.03.
- The full settings table and the decisions log are in `ENGINE.md`.

## Integrating

1. **Add the package**: done, except for linking it. `Package.swift` at the repo root builds `FinalTakeCore/`. In Xcode, add the repo root as a local package and link the `FinalTakeCore` product to the app target. Don't add the files to the app target directly: that target defaults code to the main thread. The package declares iOS 17 and macOS 14.
2. **iOS build not yet verified**: the core uses only Vision, Core Image, ImageIO and Core Text (no AppKit/UIKit), but this Mac didn't have the iOS platform installed, so the first iOS compile will happen in your Xcode.
3. **Photos from PhotoKit**: done. Request the photo's data and pass it to `FinalTakeInput(id:imageData:captureDate:)`.
4. **Memory**: analysis is at full resolution (12 MP ≈ 48 MB per decoded image). `FinalTakeInput` limits photos to 4096 px on the longest side (about 50 MB each), so results are at most about 12 MP.
5. **Saving**: the app saves the result as a **new photo**, so no original is changed (see the spec, Saved output).

## Changes since the original handoff

None of these has been compiled or run yet: that is Milestone 0 in the spec.

| Change | Where |
|---|---|
| One entry point with progress, cancellation, typed errors and an outcome | `FinalTakeEngine.swift`, `FinalTakeTypes.swift` |
| `BaseSelector.choose` returns nil when there is no group. Before, unrelated photos were reported as "everyone looks good" | `FinalTake.swift` |
| A face that can't be aligned is reported in `unfixed`. Before, it stopped the whole run | `FinalTake.swift` |
| Swaps keep the base photo's color profile, and donors with another profile are converted first | `ColorSpaceMatcher.swift`, `InnerFaceSwapper.swift` |
| New setting `maxAppearanceDistance`, an absolute "not the same person" limit. **It is off (0) until calibrated on real photos** | `PersonMatcher.swift`, `Thresholds.swift` |
| Public `SessionPhoto` initializer; decoding shared by the folder loader and the app | `Session.swift` |
| Unit tests that need no Vision and no photos | `FinalTakeCoreTests/` |

## Known limits and next ideas

- Matching relies mostly on position and size, and the feature print is a general image measure, not face recognition. Until `maxAppearanceDistance` is calibrated, strangers in unrelated photos can be matched. See "Calibration findings from Lite Milestone 5": a single distance limit probably isn't enough.
- Nothing detects a face that is partly blocked. A fully hidden face isn't detected at all, so that person counts as missing.

- Yaw from Vision is coarse on small faces (often 0° or ±45°), so the 15° *max pose difference* effectively means "same coarse pose".
- Smile: mouth-landmark geometry plus Core Image's `CIDetector` smile flag (older API, still available). A mouth open mid-speech can read as a smile; smile upgrades are on by default (`preferSmiles`) and always judged.
- Vision occasionally detects non-faces (hands, once in dataset5); they score poor and are not matched as group members if they appear in few photos.
- "Eyes closed" uses one global threshold; judging it relative to each person's own most-open frame would handle outdoor squinting better.
- Blending is a feathered mask with per-channel color matching; Poisson blending would help harder lighting differences.
- Only inner-face swaps (brows, eyes, nose, mouth). People who moved a lot are reported, not fixed (by design for version 1).
- The macOS 15 / iOS 18 image aesthetics score isn't used yet (this Mac is on macOS 14); it would be a good base-photo tie-breaker.

## Calibration findings from Lite Milestone 5

Written for whoever takes engine effort E1 (spec, Calibration). The app and the engine were not changed for this, except for the debug logging described below. `maxAppearanceDistance` is still 0.

**What was measured.** FinalTake Lite, Debug build, on an iPhone Air, December 2026. Photos: 10 of one real group (not in the repo), one of them with an extra person who is not in the others, and another with a stray person in the background; a 7-photo set mixing four of the real group's photos with three of the six AI sample photos; and a 6-photo set. The `distance` of a face is the Vision feature-print distance from the person's first face (the reference photo's face), which is what `matchDistances` holds.

**What the numbers show**

| Set | What it contains | Distances |
|---|---|---|
| 10 real-group photos (66 matches) | One group, plus an extra person in photo 1 and a stray in photo 9 | 55 of 66 at 0.122 to 0.413. Then a gap, and 11 from 0.638 to 1.014 |
| 7 mixed photos (35 matches) | Real group and AI sample group | 27 at 0.127 to 0.283. Eight from 0.779 to 1.076, which should include the stranger matches |
| 6 AI sample photos, earlier | One fictional group (25 matches) | 0.235 to 0.732 |

- Distances up to about 0.41 were all the same person.
- The 11 large distances in the 10-photo set come from photos 1, 2, 9 and 10 only, not spread across all photos. In the same set, P2 was 0.97, 0.91 and 0.89 from the reference in photos 1, 2 and 10, but 0.13 to 0.39 in photos 3 to 8. P3 behaved the same way. Photo numbers are the photo's place on Home, counting from 1 at the top left and going across.
- The extra person (photo 1) and the stray (photo 9) must have been paired with someone, since no person appears only in those photos. They probably account for 2 of the 11 large distances. The rest look like real matches that are far from the reference face.
- The stranger range (about 0.78 to 1.08) and the same-person tail (0.64 to 1.01) overlap. **One absolute limit against the reference face can't separate them on this data.**

**What it suggests (not tested).** The comparison is against one face per person, the reference photo's. If that face is a blink, a turn or partly hidden, every other photo looks far from it. Try measuring each face against the closest of that person's other faces instead: a real match has a near neighbor in some photo, even when it is far from the reference; a stranger has none. Also consider choosing the reference face by its quality (`captureQuality`, eyes open, facing forward) rather than by photo.

**Caveats.** One real group and one AI-generated group, from one phone. Vision measures slightly differently on the iPhone than on the Mac. Photos of people who agreed to it must stay out of the repo, so repeat this with your own sets. The raw logs were not kept; the table above is all that remains of the first three runs.

**How to repeat the measurement**
1. Run a Debug build of the app on an iPhone from Xcode, with photos on the phone.
2. Choose photos (up to 10), tap Generate, and read Xcode's console. All lines are in the `generation` category.
3. Lines to read: `run photos=...` (time and memory), `outcome=... matchDistances=[...]`, and one `person Pn: photo 3 d=0.152; ...` line per person. The first photo of a person has no distance. Photo numbers are places on Home, from 1.
4. The engine returns the same data as `FinalTakeOutput.matches`: a `FaceMatch` for every matched face with its person label, photo id and distance.

## Privacy

`datasets/` and `output/` are git-ignored: test photos (family photos) stay on the developer's Mac.
