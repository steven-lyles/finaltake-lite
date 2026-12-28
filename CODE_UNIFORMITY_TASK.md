# Task: make the engine follow `CLAUDE.md`

This file is for Claude Code. Read it fully, then read `CLAUDE.md`, `ENGINE.md` and `finaltake_lite_spec_v1.2.md` before you change anything.

## Goal

The engine (`FinalTakeCore/`) and its tests (`FinalTakeCoreTests/`) follow the conventions in `CLAUDE.md`, so they look like the rest of the codebase. **No behavior may change.** This is a clean-up, not a feature.

Proof of "no behavior change" is the smoke test tool (see below): after every step, the engine must produce the same image, the same swap attempts, the same unfixed people and the same match distances as before.

## Branch and merge rules

- Work on a branch named `dev/code-uniformity`, cut from an up-to-date `main`. Push the branch and open a pull request into `main`. **Do not merge it and do not push to `main`.**
- **No engine edits on `main` while this branch is open.** If you find a bug, do not fix it here and do not ask for a fix on `main`. Describe it in the pull request and stop. Changes to other parts of the repo (the app, the spec) may continue on `main`. If `main` moves, merge `main` into your branch. Never rebase your branch.
- **The pull request must be merged with a merge commit.** Not "Squash and merge", not "Rebase and merge". Step 1 records a commit hash in `.git-blame-ignore-revs`, and squashing or rebasing rewrites hashes, so the entry would point at nothing and `git blame` would blame the whole engine on the reindent commit. A merge commit also keeps the small commits, so a regression can be found with `git bisect`. Steven merges with GitHub's "Create a merge commit".

## Scope

In scope:

- `FinalTakeCore/` (the engine)
- `FinalTakeCoreTests/` (its tests, including the author's original tests in `FinalTakeCoreTests/Original/`)
- `Package.swift`

Out of scope. Do not edit these:

- `FinalTakeApp/` (the app and its tests, project file and signing files)
- `Tools/SmokeTest/`, `scripts/` and this file. They are the yardstick, and changing them would invalidate your comparisons
- `design/`, `thresholds.json`, `Localizable.xcstrings`
- every numeric constant, threshold and default in the engine
- the spec and the other documents. If a rename or a move makes a sentence in `HANDOFF.md` or `ENGINE.md` wrong, list it in the pull request instead

## The rules (from `CLAUDE.md`)

| Rule | Limit |
|---|---|
| Indentation | 2 spaces in Swift. Markdown is exempt |
| File size | Under 500 lines. 500 to 520 is fine if there is no logical break. Over 520, split it |
| Function, struct, class, enum and extension bodies | Under 50 to 60 lines. This includes computed properties and test suites |
| Names | Meaningful and descriptive. No abbreviations |
| Public API | Every public declaration has a `///` comment. Short, with an example only when it helps |
| Stubs | Marked exactly `// TODO: Implement` |

Enums used only as namespaces (for example `FinalTakeBuilder`) count as types, so their bodies are subject to the size rule too.

## Ground rules

1. **Behavior must not change.** Move, rename, reformat and document. Do not change an algorithm, a constant, an order of operations or the way a number is computed. Floating-point results depend on the order of operations, so move expressions as they are. Do not "simplify" them.
2. **Never rename a public name.** This covers public types, functions, properties, enum cases, initializers and argument labels. **Never rename any property of a `Codable` type**, public or not: those names are JSON keys (`SwapRecord`, `Unfixed`, `BaseDecision`, `Person`, `PeopleMatch`, `Thresholds`, `FinalTakeResult.Report` and others). Renaming one changes the saved reports and breaks reading `thresholds.json`. The same goes for the cases of a `Codable` enum and for custom `CodingKeys`.
   - You may rename internal and private names that are not on a `Codable` type, and local variables and parameter names that are not argument labels.
   - If a public or `Codable` name is an abbreviation, leave it and list it under "Left alone" in the pull request. Steven will decide separately.
3. **The engine stays a separate package.** Never add engine files to the app target. Only engine source belongs in `FinalTakeCore/`: SwiftPM compiles every Swift file under that folder into the engine library, which the app links, so a test file placed there would end up inside the app. Tests go in `FinalTakeCoreTests/`.
4. **Keep `private` working.** When you split a long type, put the new `extension` blocks in the **same file**, grouped with `// MARK:`. This keeps `private` members accessible and avoids widening access levels. Only move code into a new file if the file would exceed 500 lines. If you must widen an access level, use the narrowest that compiles and say so in the pull request.
5. **Move code verbatim.** When you extract a helper, cut and paste the lines. Do not retype them or tidy them at the same time. Keep every `try`, every `Task.checkCancellation()` and every early return where it is.
6. **Small commits, one logical change each.** Every commit must build and pass the checks below.
7. **The repo is public.** Never commit a team ID, a certificate, a key or a photo. Your own photo sets stay outside the repo.
8. **Do not start Milestone 3** or any feature work.

## Test counts (when this file was written)

| Where | Count |
|---|---|
| Engine, `swift test` | 36 tests: 21 XCTest tests (the author's originals, 6 classes, in `FinalTakeCoreTests/Original/`) and 15 Swift Testing tests in 4 suites. `swift test` prints the two groups separately. A Swift Testing test with several argument cases counts as one test |
| App, Xcode | 60 results: 49 unit and 11 UI. That is 43 unit test functions, where one of them runs 7 times, plus 11 UI tests |

Engine tests do not run in the iOS Simulator. Run them with `swift test` on the Mac. The app's counts matter only for the safety-net check at the end.

## The smoke test tool

`Tools/SmokeTest/` is a small command-line tool that runs the engine on folders of photos and saves, for each folder:

- `final_take.png`, the finished image
- `report.json`, with the swap attempts (every attempt, in order), the unfixed people, the match distances and the outcome

Run it with:

```
scripts/run-smoke-test.sh <output folder> <photo folder> [<photo folder> ...]
scripts/compare-smoke-output.sh <before output folder> <after output folder>
```

Each photo folder is one set of photos of the same people. The folder's name names the set. The compare script checks the image byte for byte and the report as text, for every set, and exits 0 only if everything is identical. It also fails if a set exists on one side only.

Use two kinds of sets, and keep your own outside the repo:

- **The sample photos:** `design/sample-images/group` (six photos).
- **Your own sets:** real group photos from your own library, in folders outside the repo, for example `~/finaltake-sets/<name>/`. Use at least three sets with different situations (a clean win, a set that cannot be improved, a set with someone missing if you have one). Never copy them into the repo.

Run everything on **one Mac, with one macOS and one Xcode version**. Results from different Macs or system versions may differ in the last digits, so never compare against output made elsewhere (including Steven's). Do not update macOS or Xcode while the branch is open. If you must, make a new baseline first.

When this file was written, the sample group gave: outcome `improved`, base photo `group-05.jpeg`, 3 swap attempts, 0 unfixed people and 25 match distances. Use that only as a sanity check on your setup. The real check is comparing your own before and after outputs.

## Before you start

1. Follow `README.md` to set up: clone into a folder named `finaltake-lite`.
2. Create the branch: `git switch main && git pull && git switch -c dev/code-uniformity`.

### Step 0. Check the original engine tests

The engine author's original tests are already in the repo, in `FinalTakeCoreTests/Original/` (five files, six XCTest classes, 21 tests). They arrive with `main`, so you do not copy anything. If you cannot find them after you pull, stop and tell Steven.

- Do not move them, and do not convert them from XCTest to Swift Testing. That is a separate job. The other engine tests use Swift Testing, and `swift test` runs both kinds.
- They build their sample data in code, so they need no photos.
- Before you change anything, run `swift test`. **All 36 tests must pass on the unchanged engine.** If one fails, stop and tell Steven which test and why. Do not change the engine or weaken a test to make it pass.
- They are in scope for everything below (indentation, names, size): see "What the audit found" for what to expect.

### Step 0b. Record the baseline

On the unchanged code:

1. Run `swift test` and note the number of tests (36 when this file was written). This is your engine baseline.
2. Run the smoke test **twice** on the sample photos and all your own sets, into two different folders, for example `~/finaltake-smoke/baseline-a` and `~/finaltake-smoke/baseline-b`. Then run `scripts/compare-smoke-output.sh` on them. **They must be identical.** If they are not, stop: the output is not repeatable, so it cannot prove anything. Tell Steven which set and which values differ.
3. Keep `baseline-a` as your baseline. Every later comparison is against it.
4. Save the audit script's output (below).

## Audit script

Save this outside the repo, for example as `~/uniformity_audit.py`, and run it from the repo root with `python3 -I ~/uniformity_audit.py`. It reports, per file:

- blocks indented 4 spaces deeper than the statement that opens them (wrong: should be 2)
- type, function, initializer and computed-property bodies over 60 lines. It follows **multi-line signatures**, so a function whose parameters run over several lines is measured from its first line to its closing brace
- public declarations without a `///` comment
- files over 520 lines

It is a guide, not a judge: look at what it reports. It does not see nested closures, abbreviations or whitespace inside multi-line strings.

```python
import glob
import re
import sys

ROOTS = ["FinalTakeCore", "FinalTakeCoreTests"]
EXTRA_FILES = ["Package.swift"]
BODY_LIMIT = 60
FILE_LIMIT = 520

MODIFIERS = (
  r"(?:@\w+(?:\([^)]*\))?\s+)*"
  r"(?:(?:public|private|fileprivate|internal|open|static|final|mutating|nonisolated|override|lazy|indirect"
  r"|convenience|required)\s+)*"
)
DECLARATION = re.compile(r"^\s*" + MODIFIERS + r"(func|init|subscript|struct|class|enum|extension|actor|protocol)\b\s*([\w.<>]*)")
COMPUTED_PROPERTY = re.compile(r"^\s*" + MODIFIERS + r"var\s+(\w+)\s*:[^=]*\{\s*$")
STRING_LITERAL = re.compile(r'"(?:\\.|[^"\\])*"')
CONTINUATION_START = ("{", "where", "throws", "rethrows", "async", "->")


def code_of(line):
  """The line without string literals and trailing comments, so braces inside them are not counted."""
  line = STRING_LITERAL.sub('""', line)
  return line.split("//")[0]


def indent_of(line):
  return len(line) - len(line.lstrip(" "))


def statement_starts(lines):
  """For each line, the index of the first line of the statement it belongs to (follows open parentheses)."""
  starts, depth, start = [], 0, 0
  for index, line in enumerate(lines):
    if depth <= 0:
      start = index
    starts.append(start)
    code = code_of(line)
    depth += code.count("(") - code.count(")")
  return starts


def opening_brace_line(lines, start):
  """The line holding the `{` that opens the body of the declaration at `start`, or None if it has no body.

  The signature may span many lines: parentheses are followed until they close, and a following line that
  begins with `{`, `where`, `throws` or `->` still belongs to the signature."""
  depth = 0
  for index in range(start, min(start + 40, len(lines))):
    code = code_of(lines[index])
    for char in code:
      if char == "(":
        depth += 1
      elif char == ")":
        depth -= 1
      elif char == "{" and depth <= 0:
        return index
    if depth <= 0:
      following = next((l.strip() for l in lines[index + 1:index + 4] if l.strip()), "")
      if not following.startswith(CONTINUATION_START):
        return None
  return None


def closing_brace_line(lines, opening):
  depth = 0
  for index in range(opening, len(lines)):
    code = code_of(lines[index])
    depth += code.count("{") - code.count("}")
    if depth <= 0:
      return index
  return len(lines) - 1


def long_bodies(lines):
  found = []
  for index, line in enumerate(lines):
    if line.strip().startswith("//"):
      continue
    match = DECLARATION.match(line)
    computed = COMPUTED_PROPERTY.match(line)
    if not match and not computed:
      continue
    opening = index if computed else opening_brace_line(lines, index)
    if opening is None:
      continue
    length = closing_brace_line(lines, opening) - index + 1
    if length > BODY_LIMIT:
      keyword = match.group(1) if match else "var"
      name = (match.group(2) if match else computed.group(1)) or ""
      found.append(f"{keyword} {name} ({length} lines, from line {index + 1})".replace("  ", " "))
  return found


def wrong_indent_count(lines):
  """Blocks whose first line is indented 4 spaces deeper than the statement that opens them. Should be 2."""
  starts = statement_starts(lines)
  count = 0
  for index, line in enumerate(lines[:-1]):
    if not code_of(line).rstrip().endswith("{"):
      continue
    following = next((other for other in lines[index + 1:] if other.strip()), "")
    if indent_of(following) - indent_of(lines[starts[index]]) == 4:
      count += 1
  return count


def undocumented_public(lines):
  count = 0
  for index, line in enumerate(lines):
    if not re.match(r"^\s*public\s", line):
      continue
    above = index - 1
    while above >= 0 and lines[above].strip().startswith("@"):
      above -= 1
    if not (above >= 0 and lines[above].strip().startswith("///")):
      count += 1
  return count


def audit(path):
  lines = open(path).read().split("\n")
  flags = []
  if len(lines) > FILE_LIMIT:
    flags.append("FILE TOO LONG")
  if wrong_indent_count(lines):
    flags.append(f"blocks indented by 4={wrong_indent_count(lines)}")
  bodies = long_bodies(lines)
  if bodies:
    flags.append("long bodies: " + "; ".join(bodies))
  if undocumented_public(lines):
    flags.append(f"undocumented public={undocumented_public(lines)}")
  if flags:
    print(f"{path}  ({len(lines)} lines)\n    " + "\n    ".join(flags))
  return bool(flags)


paths = EXTRA_FILES + [p for root in ROOTS for p in sorted(glob.glob(root + "/**/*.swift", recursive=True))]
if len(sys.argv) > 1:
  paths = sys.argv[1:]
flagged = [audit(path) for path in paths]
print(f"\n{sum(flagged)} of {len(paths)} files need attention.")
```

The audit is done when it prints nothing for the engine and its tests, apart from anything you list under "Left alone" (public and `Codable` names you may not rename).

### What the audit found when this file was written

- **4-space indentation:** `FaceDetector`, `FaceScorer`, `FinalTake`, `InnerFaceSwapper`, `PersonMatcher`, `Pipeline`, `Report`, `Session` and `Thresholds`. `FinalTakeEngine`, `FinalTakeTypes`, `ColorSpaceMatcher`, `Package.swift` and the current engine tests are already 2-space.
- **Long functions (the main work, see below):** `FinalTakeBuilder.build` (121 lines), `PersonMatcher.match` (117 lines) and `InnerFaceSwapper.swap` (109 lines).
- **Long types:** `InnerFaceSwapper` (216), `FinalTakeBuilder` (178), `PersonMatcher` (165), `FaceDetector` (152), `FaceScorer` (147), `FinalTakeEngine` (95), `Thresholds` (72), `SessionLoader` (67) and `Annotator` (63).
- **Docs:** about half of the public declarations have no `///` comment.
- **File size:** no file is over 500 lines. The largest is `FinalTake.swift` with 333.
- **Tests:** all five files in `FinalTakeCoreTests/Original/` use 4-space blocks, and the classes `FinalTakeTests` and `SmileTests` are 86 lines each (over the limit; split them by behavior). The other engine tests are already 2-space.

## Steps

Do them in this order. Each step is one or more commits. Run the checks (below) before each commit, and run the smoke comparison at the end of every step.

### 1. Reindent to 2 spaces (whitespace only)

Do this first, so everything you write afterwards is already 2-space.

- Change leading indentation only. Do not touch spacing inside lines, line breaks or comment text.
- **Leave multi-line string literals alone.** Re-indenting inside `"""` blocks changes the string's value.
- Include the tests in `FinalTakeCoreTests/Original/`.
- Check: `git diff -w` must be empty. If it is not, you changed more than whitespace. Fix it before committing.
- Commit this alone, with a message such as "Reindent the engine to 2 spaces (whitespace only)". Then add its full hash to a new file `.git-blame-ignore-revs` (one hash per line, with a `#` comment line above it) in a second small commit. Mention in the pull request that people can run `git config blame.ignoreRevsFile .git-blame-ignore-revs`.
- This hash must stay valid, which is why the pull request must be merged with a merge commit.

### 2. Names

- Replace abbreviations in internal and private names and in local variables with descriptive ones. The engine has many (`sp`, `r`, `rec`, `cands`, `pf`, `ids`, `ctx` and so on). See ground rule 2 for what you may not rename.
- Do the renames with Xcode's rename refactoring or a careful search, then build and run the tests. One commit per group of related renames.
- Short names inside tiny closures (`$0`, `a`, `b` in a comparison) are fine. The rule is about names that carry meaning.

### 3. The main work: `build`, `match` and `swap`

These three functions are far over the limit and hold most of the clean-up. Do each one on its own, in this order: `swap` (a straight sequence, the easiest), `match`, then `build` (the hardest, because of `trySwaps`).

**Method, for all three:**

1. Extract **one** piece at a time, as one commit.
2. Move the lines verbatim (ground rule 5).
3. After each extraction: build, run `swift test`, then run the smoke test into a new folder and compare it with the baseline. Only continue if it is `IDENTICAL`. If it is not, undo that extraction and look at the `diff` the compare script prints.
4. Name each helper for what it decides or computes, not for where it came from.
5. Mark helpers `private` (or `private static`), and keep them in the same file.

**`InnerFaceSwapper.swap`** already has six numbered steps in its comments: alignment, mask, warp, color match, blend and seam score. Each step becomes a private static function that returns a small struct or tuple. Things to watch:

- Step 4 (color match) changes three values together: `gain`, `bias` and `placed`. Return all three from the helper. `gain` and `bias` also go into the final `SwapResult`.
- One `CIContext` (`ctx`) is created once and used by several steps. Create it once and pass it in. Do not create one per step.
- Keep the order of the renders (`renderRGBA`, `renderGray`). Do not reorder or merge them.
- The step 1 closure that picks the point sets returns three values (points, points, method text). Keep that shape.

**`PersonMatcher.match`** (the internal overload with the `distance` closure) loops over the photos. Inside the loop it defines three local functions, `app`, `cost` and `assign`, that read local variables. Things to watch:

- State that lives across photos and is changed at the end of each pass: `people`, `exemplar`, `center`, `height` and `matchedDistance`. State that belongs to one pass only: `appRaw`, `appScale`, `ids`, `hypotheses`, `bestT` and `bestA`.
- A good split is: compute the appearance distances for one photo; build the frame hypotheses; pick the best assignment; then record the matches and add new people.
- `cost` and `assign` read `center` and `height`. They must see the values as they were **at the start of the pass**. The record step changes those dictionaries only after the best assignment is chosen, so pass the values in as plain parameters and keep that order.
- Do not change the sort in `assign` (`pairs.sort { $0.cost < $1.cost }`) or the order in which `pairs` are built. Ties are resolved by that order.

**`FinalTakeBuilder.build`** contains a local function, `trySwaps`, that is called from two places (the "fix" pass and the "smile" pass). **It changes variables that belong to `build`**, so it cannot simply be pulled out as it is. This is what it uses:

| Variable | How `trySwaps` uses it |
|---|---|
| `current` | **Reads and writes.** Every swap is drawn onto `current`, and an accepted swap replaces it (`current = current.with(image: r.image)`). |
| `attempts` | **Appends.** One record per attempt, in order. |
| `photos`, `scores`, `t` (the thresholds), `judge`, `maxFaceHeight` | Read only. |
| `poseDelta` and `rescore` | Not variables: static helpers of `FinalTakeBuilder`. From inside a new struct, call them as `FinalTakeBuilder.poseDelta(...)` and `FinalTakeBuilder.rescore(...)`. |
| `unfixed`, `smileUpgrades`, `faceByID`, `decision`, `people` | Not used. The two callers use them. |

To extract it safely:

1. Create a small private struct in the same file that holds the read-only values as `let` and the two changed values as `var`, and make `trySwaps` a `mutating func` on it:

   ```swift
   /// The state that the fix pass and the smile pass share while building the Final Take.
   private struct SwapPass {
     let photos: [SessionPhoto]
     let scores: [Int: FaceScore]
     let thresholds: Thresholds
     let judge: Bool
     let maxFaceHeight: CGFloat
     /// The photo with every accepted swap applied so far.
     var current: SessionPhoto
     /// Every swap attempt, in order, rejected ones included.
     var attempts: [SwapRecord] = []

     mutating func trySwaps(...) throws -> String? {
       // The body of the old local function, moved verbatim.
     }
   }
   ```

2. In `build`, create **one** `var pass = SwapPass(...)` and call `try pass.trySwaps(...)` in both places. At the end, read `pass.current.image` and `pass.attempts` when you build the `FinalTakeResult`, and when you count `fixedCount`.
3. Do not copy `current` into a local variable before a loop. Each swap must be drawn onto the latest `current`, which includes the earlier accepted swaps for other people. A copy would silently lose them.
4. Keep these exactly as they are: `try Task.checkCancellation()` at the top of each donor iteration; `SwapError` being caught per donor with `continue` (other errors, such as the ones `rescore` throws, must still propagate, so do not widen the `catch`); the early `return nil` for the first accepted donor; the final `return lastProblem`; and the initial value `"no swap attempted"`. The callers read `nil` as "success".
5. The compiler will tell you about any captured name you forgot. A missing name is a sign the table above is incomplete. Stop and re-read the function before adding it.
6. An alternative with the same effect: keep a read-only context struct and pass `current` and `attempts` as `inout` parameters. Do not use two copies.
7. After `trySwaps` is out, the rest of `build` falls into steps that can follow the same pattern: choose the donors for a person who needs a fix, upgrade smiles, add the missing people. The first two also change `unfixed` and `smileUpgrades`, so they can become `mutating` methods on the same struct once you have added those two as `var` properties.
8. Compare the `swapAttempts` in `report.json` closely. The order and the values of the attempts are what this refactor can break.

**The other long types** (`FaceDetector`, `FaceScorer`, `PersonMatcher`, `InnerFaceSwapper`, `FinalTakeBuilder`, `FinalTakeEngine`, `Thresholds`, `SessionLoader`, `Annotator`): once their long functions are short, split what remains into `extension` blocks in the same file, grouped by purpose with `// MARK:`, each under 60 lines. Move whole members only. One type per commit.

Test suites follow the same limit. Split large suites by behavior.

### 4. Documentation

- Add a `///` comment to every public declaration that lacks one, including properties, enum cases and initializers.
- Describe what it does and what the caller needs to know (units, ranges, what `nil` means, when it throws). Do not repeat the name.
- Read the code before you write the comment. If you are not sure what something does, ask in the pull request instead of guessing.
- Fix `// TODO` markers that are not exactly `// TODO: Implement` only if they mark a stub. Leave other TODOs and ask in the pull request.

### 5. Check the whole

- Run the audit script. It should print nothing, apart from "Left alone" items.
- Read the whole diff with `git diff -w main...` for anything that is not a move, a rename, whitespace or a comment. There should be nothing.
- Run the final checks.

## Checks

| Check | When | Pass condition |
|---|---|---|
| `swift test` (Mac) | Before every commit | The same number of tests as your baseline (36 when this file was written, the original tests included), all passing |
| Smoke test and compare | After every extraction in step 3, and at the end of every other step | `IDENTICAL` against your baseline, for the sample photos and all your own sets |
| App build | Once, at the end of step 5 | The app builds for an iPhone Simulator with no errors. It proves that no public API changed. You do not edit the app |
| App tests | Once, before you open the pull request | 60 results, all passing (see "Test counts"). Load the sample photos into the Simulator first with `scripts/load-sample-photos.sh`, or the picker tests skip |

Vision requests can fail in the iOS Simulator, so run the smoke test on the Mac.

## When you finish

Push `dev/code-uniformity` and open a pull request into `main` with this description:

- **What changed:** one line per step.
- **Original tests:** confirm that all 21 still pass, and say what you changed in them (indentation, names, splitting).
- **Audit:** the before and after output of the audit script.
- **Checks:** engine test counts before and after, the app test result, and the smoke comparison output (`IDENTICAL`) for each set. Name the sets (the sample photos and your own sets by name, not the photos).
- **Widened access levels:** any, and why.
- **Left alone:** public and `Codable` names that are abbreviations, and anything else you did not change, with the reason.
- **Possible bugs:** anything you noticed in the engine but did not touch.
- **Questions:** anything you were unsure about.
- A reminder at the top of the description: **merge with a merge commit, not squash or rebase.**

Then stop. Do not merge.
