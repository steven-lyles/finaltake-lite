#!/bin/bash
#
# Runs the engine on folders of photos and saves the results, to check that an engine change
# did not change what the engine produces.
#
#   scripts/run-smoke-test.sh <output folder> <photo folder> [<photo folder> ...]
#
# For each photo folder it writes <output folder>/<folder name>/final_take.png and report.json
# (swap attempts, unfixed people, match distances). Each folder is one set of photos of the
# same people. Folders are named by their last path component, so keep those names unique.
# Compare two output folders with scripts/compare-smoke-output.sh.
#
# Run it on the Mac: Vision requests can fail in the iOS Simulator. Keep your own photo sets and
# the output outside the repository.

set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <output folder> <photo folder> [<photo folder> ...]" >&2
  exit 2
fi

repository_root="$(cd "$(dirname "$0")/.." && pwd)"
output_folder="$1"
shift

# Resolve every path first: the tool runs from a different folder.
absolute_output="$(mkdir -p "$output_folder" && cd "$output_folder" && pwd)"
photo_folders=()
for folder in "$@"; do
  photo_folders+=("$(cd "$folder" && pwd)")
done

# A release build, always, so every run uses the same build configuration.
#
# Swift orders dictionaries differently in every process, and the engine loops over some. When two
# values tie, that could change a result from one run to the next. SWIFT_DETERMINISTIC_HASHING
# turns the randomness off, so the same engine gives the same output every time.
SWIFT_DETERMINISTIC_HASHING=1 swift run --configuration release \
  --package-path "$repository_root/Tools/SmokeTest" \
  finaltake-smoke "$absolute_output" "${photo_folders[@]}"
