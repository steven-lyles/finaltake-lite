# FinalTake image prototype

> **In this repo:** this is the engine author's README, kept for its settings table, decisions log and explanations. Only the engine (`FinalTakeCore/`) and its tests (`FinalTakeCoreTests/`) are here. The original engine tests are now in `FinalTakeCoreTests/Original/`, next to the newer unit tests, and `swift test` runs both. The Mac app (`ImageProto`), the command-line runner (`ftproto`) and the `Sources/` and `Tests/` folders are not here, so the commands for them don't work here. See `HANDOFF.md` for how the app uses the engine.

A Mac prototype for FinalTake's image-processing pipeline. It runs the pipeline one step at a time on a folder of real photos so we can see and tune the results before anything goes into the iPhone app. The app's user flow is separate (Steven's repo); this is only the image side.

## Requirements

- macOS 14 or later, Xcode 15.4 or later (Swift 5.10). No other dependencies.
- Uses Apple's Vision, Core Image and SwiftUI frameworks, which come with Xcode.

## Add photos

Put each session in its own folder under `datasets/`:

```
datasets/
  dataset1/   IMG_0101.HEIC, IMG_0102.HEIC, ...
  dataset2/   ...
```

A session is several photos of the same people taken at about the same moment. In Photos, select the shots and use File › Export (unmodified originals keep the capture time). `datasets/` and `output/` are ignored by git, so family photos stay on this Mac.

## Run the app

From this folder:

```bash
swift run ImageProto
```

1. Pick a dataset on the left.
2. Run the steps in order with the buttons along the top: **Load**, **Detect faces**, **Score faces**, **Match people**, **Choose base**, **Swap faces**, **Judge**. Each step unlocks the next; re-running an earlier step discards what came after it. **Reset results** starts over, and you can switch datasets at any time.
   - **Match people** labels each person P1, P2, … consistently across photos (shown on the faces and in the table).
   - **Choose base** marks the base photo with a BASE badge; every photo card shows who's missing and who needs a fix.
   - **Swap faces** builds the result without checking it; **Judge** rebuilds it, checking every swap (see below). The **Final take** view shows before/after, a zoom per fixed person, the summary note and every swap attempt with its measurements.
3. Click a photo to see it large, with a table of every face: eye openness, head pose, gaze, quality, score and issues. Click a face in the image or the table to highlight it.
4. Move the **Thresholds** sliders: scores and colors update live. **Save** writes `thresholds.json`; **Reload** reads it back.
   The **Analysis** section sets the resolution (full by default) and the face search: whole photo only, or also 2×2 / 3×3 tiles (3×3 by default).
5. **Export** writes `output/<dataset>/report.json` and annotated images, ready to share.

### Manual swap (testing seams on any pair of faces)

Available as soon as faces are detected, without matching or base selection, so you can test swaps the pipeline would never choose (big pose differences, different lighting, even different people).

1. Select a face in the face table (or click it in the photo) and click **Set target**: the face to be replaced (magenta, "T").
2. Select another face, from any photo, and click **Set source**: the donor (cyan, "S").
3. Click **Swap** (⌘↩). The view switches to **Swap result**: toggle **Before/After** quickly to spot the seam, **Zoom to face**, and show the **Mask outline**.
4. Adjust **Manual swap** settings in the sidebar (mask size, edge feather, match color); the swap re-runs automatically.
5. **Save** writes `output/<dataset>/manual_swaps/target<T>_from<S>.png` and a `.json` with the measurements.

Measurements shown under the result:

- **Alignment error**: leftover landmark misfit after aligning the source to the target, as a fraction of face height. Low (under ~0.02) means the faces line up well; high means pose or expression differs.
- **Pose Δ**: yaw, pitch and roll differences between the two faces.
- **Edge mismatch**: mean color difference (0–255) along the feathered edge, a rough seam score. Lower is less visible.
- **Color gain**: per-channel adjustment from color matching (1 = unchanged).

How the swap works (`InnerFaceSwapper.swift`): fit a similarity transform (scale, rotation, shift) from the source's brows, eyes and nose to the target's (the lips are left out because they change shape with expression, and fitting them squeezes a smile toward the neutral mouth); mask = convex hull of both faces' brows, eyes, nose and lips (the source's mapped into place), grown by *mask size* (or by *expression mask size*, default +0.30, when the smile changes clearly, so the cheeks come along; those swaps also extend the mask over the chin, since a smile drops the jaw slightly and the mouth and chin should travel together) and blurred by *edge feather*; optional color match (per-channel mean and spread inside the mask); blend with the mask. Same-person swaps from a nearby frame on dataset1 blend naturally in about half a second at full resolution.

From the command line: `swift run ftproto datasets/dataset1 --swap 0:6` (face ids as printed).

Face colors: green good, amber fair, red poor, gray background (too small to be part of the group), blue detected but not yet scored.

Later steps (Match people, Choose base, Align & swap, Judge) are shown but disabled until their milestones land.

## How the result is built (steps 4–7)

- **Match people** (`PersonMatcher.swift`): the photo with the most faces is the reference. For each other photo, the matcher estimates how the group moved or was reframed (a similarity transform fitted from pairs of faces that look alike, keeping the hypothesis that lines up the most faces), then assigns faces by position (in face heights), face size and appearance (Vision feature print). This handles crops and zooms (dataset1's photo 0 is framed differently).
- **Choose base** (`FinalTake.swift`, `BaseSelector`): photos with everyone in the group first, then fewest faces needing a fix, then highest total score. With 3+ photos, "the group" means people seen in at least half the photos, so a passer-by in one shot doesn't decide the base.
- **Swap faces** (`FinalTakeBuilder`): for each person needing a fix, try their acceptable faces from other photos, best score first, skipping donors whose yaw/pitch/roll differs by more than *Max pose difference*. No full-photo alignment is needed: each swap aligns the face from its own landmarks.
- **Prefer smiles** (on by default): after the fixes, a person whose face is acceptable but clearly less smiling than in another photo (smile gain ≥ *Min smile gain*, default 0.25; pose close enough) gets that smile, through the same judge. The note says so ("Used a better smile for P2"). Base selection also favors smiles, since ties go to the higher total score.
- **Judge**: each swap must have alignment error ≤ *Max alignment error*, edge mismatch ≤ *Max edge mismatch*, and the swapped face, re-detected and re-scored, must now be acceptable. A failing swap is discarded and the next donor tried; if none passes, the person keeps their original face. The summary note then says what was improved and why anyone wasn't (partial improvement).

Results on the first datasets (judge on, default thresholds):

| Dataset | Photos | Result |
|---|---|---|
| dataset1 | 4 (one cropped) | 6 people matched correctly; base photo 2; P6 not fixable (no acceptable face in any photo) |
| dataset2 | 2 | 1 face fixed and accepted (alignment 0.008, edge 7.3); P5 not fixed (pose differs 45°) |
| dataset3 | 2 | Everyone good: no edits |
| dataset4 | 7 | A one-photo stray face ignored; everyone good: no edits |
| dataset5 (AI-generated, from Steven) | 6 | 2 fixes plus 1 smile upgrade, all accepted; edges 18–32 looked clean, so the default edge limit is now 35 |

## Settings reference

All settings live in `thresholds.json` (the app's **Save** / **Reload**; the command-line runner reads the same file). Missing keys fall back to these defaults.

| Key | App label | Default | What it does |
|---|---|---|---|
| `analysisMaxDimension` | Resolution | 0 (full) | Longest side photos are analyzed at; 0 = full resolution |
| `detectionTiles` | Face search | 3 | 1 = whole photo only; 2 or 3 = also search 2×2 / 3×3 overlapping crops (finds small, distant faces) |
| `eyeClosedRatio` | Eyes closed at or below | 0.15 | Eye openness (height/width) at or below which an eye counts as closed |
| `eyeOpenRatio` | Eyes fully open at | 0.25 | Openness that earns the full eye score |
| `maxYawDeg` | Max head turn (yaw) | 20 | Left/right turn still counted as facing the camera |
| `maxPitchDeg` | Max head tilt (pitch) | 20 | Up/down tilt still counted as facing the camera |
| `maxGazeOffset` | Max gaze offset | 0.15 | Pupil distance from the eye's center, as a fraction of eye width |
| `minFaceQuality` | Min face quality | 0.30 | Lowest Vision face-capture quality that counts as acceptable |
| `minFaceSizeFraction` | Background below | 0.35 | Faces shorter than this fraction of the largest face are ignored |
| `smileWeight` | Smile weight | 0.15 | Share of the face score given to smiling; never affects "acceptable" |
| `maxSwapPoseDeltaDeg` | Max pose difference | 15 | Largest yaw/pitch/roll difference between a donor face and the face it replaces |
| `maxAlignmentError` | Max alignment error | 0.03 | Judge: largest landmark misfit after alignment (fraction of face height) |
| `maxEdgeMismatch` | Max edge mismatch | 35 | Judge: largest color difference (0–255) along the feathered edge |
| `preferSmiles` | Prefer smiles | true | After fixes, also swap in a person's clearly better smile (judged like any swap) |
| `minSmileGain` | Min smile gain | 0.25 | How much more smiling (0–1) a donor must be for a smile upgrade; also the threshold for an "expression change" |
| `maxAppearanceDistance` | (none) | 0 (off) | Largest raw feature-print distance at which two faces can be the same person; calibrate on real photos |
| `swap.maskExpand` | Mask size | 0.15 | Mask growth around brows, eyes, nose and lips for same-expression swaps |
| `swap.feather` | Edge feather | 0.06 | Softness of the mask edge (fraction of face height) |
| `swap.colorMatch` | Match color | true | Match the placed face's brightness and color to the target |
| `swap.expressionMaskExpand` | Expression mask size | 0.30 | Mask growth used instead when the smile changes clearly, so the cheeks come along |
| `swap.includeChin` | (set automatically) | false | Extend the mask over the chin; the pipeline turns it on for expression changes |

### Smile controls

The two smile settings are independent:

| Prefer smiles | Smile weight | Behavior |
|---|---|---|
| On | 0.15 (default) | Smiles favored in scoring and base choice, and clearly better smiles swapped in |
| Off | 0.15 | Smiles still favored when choosing faces and the base photo; no extra smile swaps |
| Off | 0 | No smile preference at all: judged only on eyes, gaze, pose and quality |
| On | 0 | Scoring ignores smiles, but clearly better smiles are still swapped in |

"Off + 0" is the setting for people or cultures that prefer neutral expressions in photos.

## Decisions log

| Date | Decision | Why |
|---|---|---|
| Dec 2026 | Tiled face detection (3×3) at full resolution | Vision missed small, distant faces (kids, groups) even at full resolution; tiles found all of them |
| Dec 2026 | Base photo = everyone in the group, fewest fixes, best total score; group = people seen in at least half the photos (3+ photos) | Fewest edits is safest; a passer-by in one shot shouldn't decide the base |
| Dec 2026 | Inner-face swaps only in version 1; partial improvement with a plain-language note | Smallest, most natural edit; honest about what couldn't be fixed |
| Dec 2026 | Smiles count in the face score but never in "acceptable"; Prefer smiles on by default | A neutral face isn't a defect, but between equal faces people prefer smiles (Steven's AI-face test kept a neutral face) |
| Dec 2026 | Alignment uses brows, eyes and nose only (not the lips) | Lips change shape with expression; fitting them squeezed a smile toward the neutral mouth (an "unenthused" smile) |
| Dec 2026 | Mask covers both faces' features; expression changes use a larger mask (+0.30) and include the chin | A smile is wider, lifts the cheeks and drops the jaw slightly; a tight target-only mask blended it into the neutral face |
| Dec 2026 | Judge edge limit 30 → 35 | Clean swaps on AI-generated faces measured 30–32 (lighting differs between shots); bad swaps were also caught by the alignment and re-score checks |

## Run from the command line

```bash
swift run ftproto datasets/dataset1
swift run ftproto datasets/dataset1 --thresholds thresholds.json --out output
```

It runs the same steps, prints each face's verdict and writes the same report and annotated images. Add `--final` to run the whole pipeline (match, choose base, swap, judge) and save `final_take.png` and `final_take.json`:

```bash
swift run ftproto datasets/dataset2 --final
```

## Tests

```bash
swift test
```

## Code layout

| Path | What's there |
|---|---|
| `Sources/FinalTakeCore/` | All image logic, no UI; moves into the iPhone app unchanged |
| `  Session.swift` | Load a dataset folder: upright (EXIF orientation applied), full resolution by default, sorted by capture time |
| `  FaceDetector.swift` | Vision: face boxes, landmarks (eyes, pupils, contour), yaw/pitch/roll, capture quality; tiled search and duplicate merging |
| `  FaceScorer.swift` | Eye openness, gaze offset, head pose and quality checks, the 0–1 score and status |
| `  PersonMatcher.swift` | Which faces are the same person across photos (handles reframing) |
| `  FinalTake.swift` | Base selection, automatic swaps, the judge, the summary note, final export |
| `  InnerFaceSwapper.swift` | Inner-face swap: landmark alignment, feathered mask, color match, blend, seam measurements |
| `  Thresholds.swift` | The tunable knobs (including swap settings), saved as `thresholds.json` |
| `  Pipeline.swift` | The step list and what each step is for |
| `  Report.swift` | JSON report, annotated images, export |
| `Sources/ImageProto/` | The Mac app (SwiftUI) |
| `Sources/ftproto/` | The command-line runner |
| `FinalTakeCoreTests/Original/` | The original unit tests: scoring math, thresholds, tiling and merging, swap geometry |

All coordinates in FinalTakeCore are pixels of the upright analysis image, with the origin at the top left.

## How faces are found

Vision analyzes each image at its own internal working size, so small, distant faces (kids, groups photographed from far away) can be missed however many pixels it's given. Analyzing at full resolution alone didn't help on our first dataset. So detection also runs on a grid of overlapping crops (tiles), where each face is larger relative to the frame, and duplicates found in more than one pass are merged (the most confident copy is kept). On dataset1 (4 photos, 6 people), whole-photo detection found 1–5 faces per photo; 2×2 or 3×3 tiles found all 6 in every photo, in under a second for the set.

## How faces are scored

- **Eye openness**: the eye outline is treated as an ellipse with the same area and width; openness = height / width. Open eyes are typically about 0.25–0.35; closed about 0.05–0.12. This works for any number of outline points and isn't affected by head tilt.
- **Facing the camera**: head yaw (left/right) and pitch (up/down) within the limits.
- **Looking at the camera**: pupil distance from the eye's center, as a fraction of eye width. Vision's pupil estimate can be coarse, so check this on real photos before relying on it.
- **Quality**: Vision's face-capture quality (blur, lighting, pose). Best for comparing faces within one session.
- **Background**: faces shorter than a set fraction of the largest face are ignored.
- **Smile**: 0–1 from the mouth landmarks (how far the mouth corners lift, mouth width relative to the face, mouth opening), nudged up or down by Core Image's smile detector. Smiling adds to the score but never makes a face unacceptable: a neutral face is not a defect.
- **Score**: 40% eyes, 25% head pose, 15% gaze, 20% quality, then blended with the smile score by *Smile weight* (default 0.15). A face is **good** only if it passes every check.

## Status

All seven steps work end to end. Ideas for next: judge "eyes closed" relative to each person's own most-open frame (handles squinting outdoors), Poisson blending for harder lighting differences, and the macOS 15 / iOS 18 aesthetics score as a base-photo tie-breaker. See HANDOFF.md for integrating FinalTakeCore into the iPhone app.
