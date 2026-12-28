#!/bin/bash
#
# Adds the six sample photos to a Simulator's Photos library.
#
# The photo picker UI tests need at least 4 photos in the library of the Simulator they run
# on, and skip themselves otherwise. Start the Simulator first, then run this once:
#
#   scripts/load-sample-photos.sh              # the Simulator that is running
#   scripts/load-sample-photos.sh <device id>  # a specific one, if several are running
#
# Find device ids with: xcrun simctl list devices booted
# Running it again adds a second copy of the photos. That does no harm, but it is not needed.

set -euo pipefail

device="${1:-booted}"
repository_root="$(cd "$(dirname "$0")/.." && pwd)"
photos=("$repository_root"/design/sample-images/group/group-0*.jpeg)

if [ ! -e "${photos[0]}" ]; then
  echo "Could not find the sample photos in $repository_root/design/sample-images/group/" >&2
  exit 1
fi

if [ "$device" = "booted" ]; then
  running_count="$(xcrun simctl list devices booted | grep -c "(Booted)" || true)"
  if [ "$running_count" -eq 0 ]; then
    echo "No Simulator is running. Start one first (run the app in Xcode, or open Device Hub)." >&2
    exit 1
  fi
  if [ "$running_count" -gt 1 ]; then
    echo "More than one Simulator is running, so it is unclear which one you mean:" >&2
    xcrun simctl list devices booted | grep "(Booted)" >&2
    echo "Run again with the device id in the parentheses: scripts/load-sample-photos.sh <device id>" >&2
    exit 1
  fi
fi

xcrun simctl addmedia "$device" "${photos[@]}"
echo "Added ${#photos[@]} sample photos to the Simulator ($device)."
