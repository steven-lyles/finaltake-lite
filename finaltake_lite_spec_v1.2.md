## FinalTake Lite – Implementation Spec (v1.2)

> **For Claude Code:** This is the source of truth for the FinalTake Lite iOS app. It replaces `finaltake_lite_spec_v1.md`, which is kept only for history. Items marked **(Proposed)** are defaults; build to them unless told otherwise. Items in [Open questions](#open-questions) are undecided: leave a `// TODO(spec):` comment instead of inventing behavior. General coding rules are in `CLAUDE.md`.

### Overview

In a set of group photos, every shot has someone who is blinking or looking away. FinalTake Lite takes a series of photos of the same group, finds each person in every shot, and builds one picture in which everyone looks their best: **the Final Take**. Faces are always the person's own, taken from another shot, never generated.

The user taps once to generate the Final Take, then saves or rejects it.

This version is a **public prototype**, not a final product. The real engine is in this repo.

### Scope

**In scope**
- Auto-load up to 6 recent photos taken close together, clear them, or choose photos manually.
- One-tap generation with the FinalTakeCore engine.
- Save or reject the result.
- About screen with version, logo and feedback address.

**Not in this version** (planned for Pro; don't build or stub them): Share screen, Settings, Help, correction switches, social app links, a main menu, choosing a face by hand.

**Known limit:** a face that is hidden or partly blocked is not specifically detected or repaired. Don't promise it in app text or in the App Store description.

**Known limit until E1 is done:** photos of different groups may be combined, because the engine can still match strangers (see [Calibration](#calibration-engine-effort-e1-required-before-any-release)). This is for developers and testers, not for app text or the App Store description.

---
## Project

### Technical requirements

| Item | Requirement |
|---|---|
| Platform | iPhone only, portrait only. The foldable iPhone Duo is not supported in Lite. |
| Minimum iOS | **26.0**. iOS 27 runs on the same iPhones (iPhone 11 and later). Apple Intelligence is not used or required. |
| UI | SwiftUI, Swift 6 with strict concurrency, `@Observable` view models |
| Design | Apple [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines); [SF Symbols](https://developer.apple.com/sf-symbols/) for all icons |
| Appearance | Dark only. **`#1c1c1e`** background on every screen (Home, Final Take and the About sheet) |
| Units | Points, not pixels. Respect safe areas. Relative layout, no fixed screen widths |
| Accessibility | An `accessibilityLabel` on every icon-only button, Dynamic Type for all text, 44×44 pt minimum tap targets |
| Localization | English only, but every user-facing string goes in a String Catalog |
| Storage | No database. `@AppStorage` only for small flags such as a dismissed notice |
| Network | The app sends nothing. The one exception is iOS downloading the user's own photos from iCloud |

### Folder map

| Path | What it is |
|---|---|
| `FinalTakeApp/` | Xcode project (`.xcproj` JSON format, needs Xcode 27 or later). App code goes in `FinalTakeApp/FinalTake Lite/`; files added there join the app target automatically |
| `FinalTakeCore/` | The engine |
| `FinalTakeCoreTests/` | Engine unit tests: no Vision, no photos |
| `Package.swift` | Builds the engine as a Swift package |
| `HANDOFF.md`, `ENGINE.md` | How the engine works, its settings and its decisions log |
| `design/` | Flowchart, mockups, icons and sample photos |

### Repo rules
- The repo is **public**. Never commit certificates, provisioning profiles, team IDs, keys, tokens or real photos.
- The engine stays a **separate package**. Never add its files to the app target: that target defaults code to the main thread, which would freeze the screen during generation.
- Existing engine files keep their 4-space indentation and current function sizes, so they stay comparable with the engine author's copy. New files follow `CLAUDE.md`.
- `design/icons/` is brand artwork, all rights reserved, and not covered by the MIT license.
- Work on one milestone at a time. At the end of each: build, run the tests, summarize what changed and what's left, and stop for review.
- Small commits, one logical change each.

### Design references

| Source | Decides |
|---|---|
| `design/flow/app-usage-flow.png` | Navigation: every arrow is an action or outcome to implement |
| `design/mockups/*.png` (1260×2736 px = 420×912 pt @3x) | How each screen looks |
| This spec | Behavior, and anything the images don't show |

If they disagree and this spec doesn't already settle it, stop and ask.

**Settled differences**
- The app asks no confirmation questions, as in the flowchart. Don't add any. The only pop-ups are iOS permission requests and the alerts described in this spec.
- The generating overlay, permission states and alerts use standard iOS components, so they have no mockups.
- Mockup clocks, status bars and small alignment differences between the two Home images are not design decisions. Use one title position for both.

The flowchart's source, for people only, is [App Usage Flow in Lucid](https://lucid.app/lucidchart/a3f39d5b-07aa-424b-bebe-955d8dcd0ef4/edit). When it changes, re-export the PNG in the same commit as the matching spec change.

**Mockup files:** `home-photos-selected`, `home-no-photos`, `photo-selection`, `final-take`, `about-contact-info`. The `group-0N-thumb` files are cropped thumbnails used to build the mockups.

**Sample images** (`design/sample-images/`): six AI-generated photos of five fictional adults (`group/group-01` to `group-06`, in shooting order, 14 to 27 seconds apart) and `final-take.jpeg`, a stand-in for engine output.
- Load them in the Simulator with `scripts/load-sample-photos.sh` (it wraps `xcrun simctl addmedia`; the README has the steps). Without them the photo picker UI tests skip.
- `final-take.jpeg` is for SwiftUI previews of the Final Take screen and for the save test. The running app never shows it.
- They may be used as an engine **smoke test** (does it run and return a result?). They don't show real quality, speed or memory use: they are 1 MP, and iPhone photos are 12 to 48 MP.
- Never ship them in the release app. Keep them in the test target or in debug-only resources. The six group photos are debug-only resources of the app target (`EXCLUDED_SOURCE_FILE_NAMES[config=Release]`), so the scripted library works on a real iPhone. `scripts/check-release-has-no-photos.sh` checks that a Release build has none.
- `final-take.jpeg` has no metadata on purpose, so the save test can prove the date and location were copied from the base photo.

---
## App flow

```
Launch ── first time: ask for photo access
  │
  ▼
HOME ── info ─────────────► About sheet ── ✓ ──► Home
  │ ── reset ─────────────► Home, no photos
  │ ── choose photos ─────► Photo picker ── ✓ ──► Home, photos added
  │
  └── generate ──► Generating overlay ── Cancel ──► Home
                        │
                        ├── improved ─────────► FINAL TAKE
                        └── anything else ────► Alert ── OK ──► Home

FINAL TAKE ── save ───────► saved to Photos ──► Home
           └─ start over ─► Home (image discarded)
```

Final Take has exactly two exits: **Save** and **Start over**. Home keeps the same photos after either one, after a cancel and after an alert.

---
## Shared components

- **`CircleIconButton`**: SF Symbol in a gray circle (`Color(.systemGray5)`), at least 44 pt. Used for About (`info`) and the About sheet's `checkmark`.
- **`CornerIconButton`**: white SF Symbol, no background, 44 pt tap target. Used for Reset and all bottom-row buttons. When disabled, it is dimmed as in `home-no-photos.png`.
- **`RemoveBadge`**: white `xmark` on a blue circle with a white outline. The visible badge is smaller than its 44 pt tap target.
- **`BestPhotoBadge`**: gold `star.fill` on a blue circle with a white outline, the same size as `RemoveBadge`. It only marks a photo and can't be tapped. VoiceOver reads it as "Best photo".
- **`Layout`**: one enum for all margins, spacing and sizes. Start from 32 pt side margins and 14 pt grid spacing, measured from the mockup (Proposed).

---
## Screens

### Launch and photo access

On first launch, call `PHPhotoLibrary.requestAuthorization(for: .readWrite)`. iOS has no read-only level.

| Access | Home shows |
|---|---|
| Full | The auto-loaded photos |
| Limited | The same, from the photos the user allowed, plus a small dismissible notice: "FinalTake can only see the photos you selected." with a **Choose More** button |
| Denied or restricted | The no-photos screen, with "Allow photo access to load your latest shots automatically." and an **Open Settings** button. The photo picker still works, because it needs no permission |

- **Choose More** opens iOS's own screen for choosing which photos the app may see (`presentLimitedLibraryPicker`), not the photo picker below. When the user finishes, Home reloads as it does after the background (see Home).
- The notice stays dismissed until the app is next launched. The choice is not saved, so `@AppStorage` and a privacy manifest are not needed for it.
- Set `PHPhotoLibraryPreventAutomaticLimitedAccessAlert` to `YES`, so iOS does not show its own limited-access alert on top of the notice.
- The "Allow photo access" message belongs to the no-photos screen. It goes away as soon as Home holds a photo, for example one chosen with the picker.
- When the user comes back from Settings with access changed, Home treats it like any return from the background.

### Home

**Top row:** About (`info`, left), title "Selected Photos", Reset (`arrow.clockwise`, right, label "Clear photos").

**Auto-loaded photos**
1. Take the newest images in the library, ignoring videos and screenshots.
2. Start with the newest one and add the next older photo while it was taken **within 5 minutes** of the photo before it (Proposed), so the whole set may span longer than 5 minutes. Stop at the first longer gap, at a photo without a date, or at **6** photos.
3. If fewer than 2 qualify, show the no-photos screen.

This keeps unrelated photos out of the set. It doesn't apply to photos the user chooses.

**Order:** oldest first, by capture date, from top left. A photo without a date goes last.

**Limit:** 10 photos. Use `FinalTakeEngine.maximumImageCount` everywhere, never a typed-in number, so the limit can change in one place.

**Grid:** up to 10 square, aspect-fill thumbnails, scrolling when needed.

| Photos | Columns |
|---|---|
| 1–2 | 1 |
| 3–6 | 2 |
| 7–10 | 3 (a last row that isn't full is centered) |

- Each cell has a `RemoveBadge` at its lower right. It removes the photo from the set, never from the library.
- After an `alreadyBest` result, the photo the engine picked carries a `BestPhotoBadge` at its upper right. The mark disappears when the user removes, adds or clears photos, or taps Generate again.
- **No photos:** two empty outlined squares and "Add at least 2 photos", as in `home-no-photos.png`. Reset and Generate are disabled.
- **One photo:** show it with the same hint. Generate is disabled and Reset is enabled.
- **Reset** clears the set at once, without a prompt.
- The set lasts while the app is running. On return from the background, auto-load again **only if the user hasn't changed the set**. Removing, adding, clearing and generating all count as changes, so the photos behind a Final Take are always still there to generate again. If a chosen photo has since been deleted from the library, drop it. Check this only with full access: with limited or denied access, a photo the app can't find may only be hidden from it, so keep it.

**Bottom row**
- **Generate** (`wand.and.sparkles`, left): shows a full-screen overlay with a progress bar and **Cancel**, and calls the engine. Disable screen auto-lock while it runs.
- **Choose photos** (`photo.stack`, right): opens the photo picker.

### Photo picker

Use the system `PhotosPicker` with `selectionBehavior: .ordered`, `maxSelectionCount` set to the free places left (10 minus the photos on Home), `matching: .images` and `photoLibrary: .shared()`. The last one supplies identifiers, which are needed to find duplicates. The picker itself needs no permission. Each time it opens, start with nothing selected.

After ✓, add the selection to the photos on Home and skip duplicates. There is no prompt and no "replace": to start over, the user taps Reset first, or removes single photos with their `RemoveBadge`.

**At 10 photos:** disable Choose photos and show the hint "10 photos is the limit. Remove one to add another."

Photos chosen this way may not be readable through the photo library (limited or denied access), so load them from the picker item, not by identifier. Make the grid thumbnail from the loaded data. Take the capture date, used for the order, from the photo's EXIF "date taken", read as local time because EXIF has no time zone. Auto-loaded photos use the library's creation date. Skip any item that fails to load.

### Final Take

- No buttons at the top, and no swipe back.
- Title "The Final Take" (`.largeTitle`), then the image at full screen width, scaled down only if it is too tall.
- **Partial result:** when `unimprovedFaceCount` or `missingPersonCount` is above 0, show one short secondary line under the image. If both are, use the first message:

| Case | Text |
|---|---|
| Some faces not improved | "Improved 2 of 3 faces. The others didn't have a better match." (total = improved + unimproved) |
| Someone isn't in the base photo | "Someone in your group isn't in this picture." |

- **Save** (`arrow.forward.folder`, left): saves to Photos, then returns to Home and briefly shows "Saved to Photos". Disable both buttons while saving. If saving fails, stay here and say why.
- **Start over** (`arrow.clockwise`, right): returns to Home at once, without a prompt. The unsaved image is discarded. The photos are still on Home, so the user can generate it again.

### About

A sheet with the title "About" and a `checkmark` button. From top to bottom, as in the mockup:
1. `final-take-icon-image.png`, about a third of the screen width.
2. "FinalTake Lite", then "Version 1.0.1 build 098231" (from `CFBundleShortVersionString` and `CFBundleVersion`).
3. "Built in the…", "Ōkami Forge", `okami-forge-footer-900.png`, then "A Steven Lyles Venture" in italics. The last line is not part of the image file.
4. "Feedback & Issues:" and okami.forge@pm.me as a blue `mailto:` link.

### App icon

The App Store icon must be a square, full-bleed 1024×1024 image with no transparency. `final-take-iOS-Default-1024x1024@1x.png` can't be used as it is, because its corners are transparent.
- **For now:** `AppIcon-1024.png` in the asset catalog, made from `final-take-icon-image.png` on a square with the designed icon's dark gradient. It has no dark or tinted version.
- **For release:** a final square PNG or a layered Icon Composer file.

---
## Engine

The app imports the `FinalTakeCore` package and calls one type, `FinalTakeEngine`. **The code is the reference** (`FinalTakeEngine.swift` and `FinalTakeTypes.swift`); this is a summary. There is **no mock engine** in this project: the app always runs the real one.

```swift
public struct FinalTakeEngine: Sendable {
  public init(thresholds: Thresholds = Thresholds())
  public func generate(from inputs: [FinalTakeInput],
                       progress: @escaping @Sendable (Double) -> Void) async throws -> FinalTakeOutput
}
```

| Type | What the app needs to know |
|---|---|
| `FinalTakeEngine` | The engine. Create one and call `generate` |
| `FinalTakeError` | Everything `generate` can throw |
| `FinalTakeInput` | Create it from a photo's file data. That applies the orientation and limits the longest side to 4096 px |
| `FinalTakeOutput` | `image`, `baseImageID`, `outcome`, `improvedFaceCount`, `unimprovedFaceCount`, `missingPersonCount`, plus `matchDistances` and `details` for debug logs |

**Contract**
- Takes 2 to 10 photos, runs on the device and off the main thread, and never uses the network.
- Reports progress from 0 to 1. Cancel the surrounding `Task` to stop; it stops at the next photo or swap, not instantly.
- The result has the base photo's size, up to 4096 px on the longest side (about 12 MP), and its color profile. HDR data is not kept.
- Settings come from `Thresholds()`. `thresholds.json` lists the same values for reference and tools; the app doesn't load it.
- Never show `details.note` to users. It says things like "P2 moved too much".

**Loading photos**
- Library photos: request the current version's data with `isNetworkAccessAllowed = true`. Photos may have to come from iCloud, so the overlay appears before loading starts.
- Load one photo at a time and release its file data once decoded. Keep the base photo's metadata available for saving.
- Progress: loading fills the first 20% of the bar, the engine the rest (Proposed).

### Outcomes and messages

| Result | What the app does |
|---|---|
| `improved` | Opens Final Take |
| `alreadyBest` | Alert: "Good news: everyone already looks their best in one of these photos. It's marked with a star. There's nothing to fix." Home marks the photo the engine picked (`baseImageID`) with a `BestPhotoBadge` |
| `couldNotImprove` | Alert: "We couldn't improve these photos. Try a few more shots taken close together." |
| `notEnoughImages` | Alert: "Add at least 2 photos to create a Final Take." |
| `tooManyImages` | Alert: "Use up to 10 photos." |
| `noFacesDetected` | Alert: "We couldn't find any faces in these photos." |
| `scenesDoNotMatch` | Alert: "These don't look like photos of the same group. Try photos taken together." |
| `imageLoadFailed` | Alert: "One of your photos couldn't be loaded. Check your connection or remove it, then try again." |
| `cancelled` | No alert; back to Home |
| `internalFailure` | Alert: "Something went wrong creating your Final Take. Please try again." The details go to the debug log |

Put this table in **one plain function** that takes the output or error and returns what to show. It can then be tested completely without running the engine.

Every alert has one **OK** button that returns to Home with the photos unchanged. There is no "not enough memory" alert: iOS ends an app that runs out of memory without giving it a chance to show one. The 4096 px limit is there to prevent that.

### Saved output
- Always save a **new photo**. Never edit an original.
- HEIC, or JPEG if HEIC encoding fails, with the result's color profile.
- Copy the base photo's capture date and location. Set orientation to normal, because the result is already upright.
- If the picker removed the location, save without one.
- Ask for add-only access on the first save if the app doesn't already have library access.

### Calibration: engine effort E1, required before any release

**This is a separate engine effort, not part of the Lite app milestones.** It is owned by the engine developer. Before starting, read `HANDOFF.md`, section "Calibration findings from Lite Milestone 5": it has the measurements taken so far, what they suggest, and how to repeat them. The app already logs what is needed in debug builds.

The engine can currently mistake strangers for the same person, because its absolute limit, `Thresholds.maxAppearanceDistance`, is **off (0)**. Auto-load reduces the risk, but photos chosen by hand can still trigger it. The limit can't be guessed; it has to be measured:

1. In debug builds, log `matchDistances` after each run. (Done: the app also logs one line per person, with the photos they were found in and each distance.)
2. On a real iPhone, run at least 10 sets of the same group and at least 10 sets that mix different people. Use photos of people who agreed to it, and keep them out of the repo.
3. Choose a limit between the two ranges, and set it as the default in `Thresholds.swift` and in `thresholds.json`.
4. Run both sets again: no stranger is matched, and real groups still work.

If the two ranges overlap too much to separate, stop and report it. The engine would then need a different way to compare faces. The Milestone 5 measurements show such an overlap with the current method (one distance from each face to the person's first face), so expect to need a different comparison. `HANDOFF.md` suggests one.

---
## Testing

| What | How | Where it runs |
|---|---|---|
| Engine rules | `FinalTakeCoreTests` (Swift Testing) | Mac: `swift test` |
| App logic | Swift Testing on plain functions and a fake photo source: auto-load grouping, order, 2–10 limits, duplicates, free places left, refresh after background, and every row of the outcomes table using hand-made outputs and errors | Simulator |
| Navigation, no generation | One UI test for each flowchart arrow on Home, the picker and About | Simulator |
| Navigation through Final Take | UI tests with the real engine on the sample photos: Generate, Cancel, Save and Start over | iPhone |
| Saving | Unit test that the saved file has the base photo's date, location and color profile | Simulator |
| Engine smoke test | The six sample photos through `FinalTakeEngine` | Mac or iPhone. Vision requests can fail in the Simulator |
| Real photos | Speed, peak memory, color and result quality, with 6 and with 10 photos | iPhone, including the oldest one available |
| Accessibility | VoiceOver labels, largest text size, tap targets | Simulator and iPhone |

Put the photo library behind a protocol so tests can replace it. Don't do that for the engine.

**Scripted photo library (debug builds only).** UI tests must not depend on the Simulator's library or on the permission prompt, so debug builds read launch arguments: `-seedSamplePhotos` makes the library hold the six sample photos, and `-fakePhotoAccess full|limited|denied` sets the access level (default `full`). With neither, the app uses the real library. `-savedMessageSeconds N` keeps "Saved to Photos" on screen for N seconds instead of 2, because UI tests look for it only about once a second. Release builds ignore all three.

**Picker UI tests** use the real system picker, which shows the Simulator's own library. They need at least 4 photos there and are skipped otherwise (see Sample images for `simctl addmedia`).

---
## Milestones and acceptance criteria

**M0. Project and engine build.** Link the package: in Xcode, add the repo root as a local package and link `FinalTakeCore` to the app target.
- [x] The app and the engine build for iOS with no errors. This is the engine's first iOS build, and the recent engine changes have never been compiled.
- [x] `swift test` passes on the Mac.
- [x] The engine smoke test returns a result on the sample photos, and its colors match the base photo.

**M1. Screens.** Home (with and without photos), overlay, Final Take and About, built as SwiftUI previews with the sample images. Generate does nothing yet (`// TODO: Implement`).
- [x] Every screen matches its mockup on the smallest and largest supported iPhones.
- [x] About opens and closes, and Reset leads to the no-photos screen. Each has a UI test.

**M2. Photos.** Access states, auto-load, and adding photos with the picker.
- [x] Full, limited and denied access behave as in the table.
- [x] App logic tests for the photo set pass, and every arrow to and from the picker has a UI test.

**M3. Generation.** Loading, progress, cancel, outcomes, and moving to and from Final Take.
- [x] Every row of the outcomes table has a unit test.
- [x] The Generate, Cancel and Start Over UI tests pass on an iPhone.
- [x] A real set of 6 photos works on an iPhone, and Cancel returns to Home.
- [x] The screen stays responsive during generation.

**M4. Saving.**
- [x] The new photo appears in Photos with the base photo's date and location, and no original has changed.
- [x] The Save UI test passes on an iPhone.
- [x] A refused permission keeps the user on Final Take with an explanation.

**M5. Device testing.**
- [x] 10 photos finish on the oldest available iPhone (an iPhone Air) without the app being ended. Speed and peak memory are written down under Speed goal.
- Calibration moved to E1 below. M5 found the engine problem; fixing it is not part of the Lite app milestones.

**M6. Release preparation.**
- [ ] The accessibility checks pass.
- [ ] Final app icon, privacy policy URL and App Privacy answers are ready.
- [ ] A privacy manifest is included if `@AppStorage` is used.
- [ ] The iPhone Duo is left out of the supported devices. Find out in M6 how Xcode and App Store Connect let a release exclude it, and write the setting down here.

**E1. Engine: telling people apart.** A separate effort by the engine developer, in parallel with M6. It blocks the App Store submission, not M6. Details are in [Calibration](#calibration-engine-effort-e1-required-before-any-release).
- [ ] `maxAppearanceDistance` is set from measurements, and mixed-people sets are refused.
- [ ] Real groups still work: the same-group sets are still treated as one group, including photos where a person blinks, turns or is partly hidden.

**Speed goal:** a few seconds for about 6 photos on a recent iPhone. This is a goal, not a limit. Measure first, then tune; detection takes the most time.

**Measured in Milestone 5** (an iPhone Air, a Debug build, photos of one real group, December 2026):

| Photos | Time | Memory at start | Peak memory |
|---|---|---|---|
| 6 | 4.2 s | 74 MB | 306 MB |
| 7 | 5.2 s | 78 MB | 369 MB |
| 10 | 6.6 to 7.4 s | 44 to 45 MB | 664 to 670 MB |

The 6-photo time meets the goal. Memory grows with the photo count, so the 10-photo peak is the number to watch on older phones. A Release build was not measured; the engine runs the same code, but Release may be faster.

---
## Open questions

1. **Email signup** for news about FinalTake Pro and Compositor: undecided. The App Privacy answer "no data collected" holds only without it.
2. **Final sizes:** title size, margins and spacing after visual refinement.

---
## Changes from v1

- The app now uses the real engine through one call. The v1 API draft, its correction switches and its `couldNotMatchPeople` and `insufficientMemory` errors are gone.
- Removed leftovers from Pro: Share, Settings, Help, main menu, social apps.
- Mockups now decide the background color, photo order and About layout.
- Auto-load groups photos by time. Partial results get a line of text.
- "Use This Photo" was removed from the "already best" alert: without a Share screen, it could only save a second copy of a photo the user already has. Found on a device in Milestone 5: the alert didn't say which photo was the best one, so Home now marks it with a star.
- Choosing photos only adds to the set, and Start over goes straight to Home. Both prompts ("Replace or Add" and "Save your Final Take?") are gone.
- Results are limited to about 12 MP.
- Added the app flow, testing, calibration, milestones and acceptance criteria. Project rules moved here from `CLAUDE.md`.
- Settled during Milestone 2: what "Choose More" does, how long the limited notice stays dismissed, when the deleted-photo check applies, where picked photos get their date, and the debug launch arguments for UI tests.
- Calibration moved out of Milestone 5 into engine effort E1. Milestone 5 measured speed and memory and found that the current matching can't separate strangers from real matches by one distance limit. When no photo needs fixing, Home now marks the best photo with a star.
- The iPhone Duo is dropped from Lite, so its layout is no longer an open question. Lite supports iPhones in portrait only.
