#!/bin/bash
#
# Compares two output folders made by scripts/run-smoke-test.sh and says whether they match.
#
#   scripts/compare-smoke-output.sh <before folder> <after folder>
#
# For every set it compares final_take.png byte for byte and report.json as text. Exits 0 when
# everything is identical, and 1 when anything differs or a set is missing from one side.

set -uo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <before folder> <after folder>" >&2
  exit 2
fi

before="$1"
after="$2"
differences=0
checked=0

# Every set name that appears on either side, once.
set_names="$( (ls -1 "$before"; ls -1 "$after") 2>/dev/null | sort -u)"

while IFS= read -r set_name; do
  [ -n "$set_name" ] || continue
  [ -d "$before/$set_name" ] || [ -d "$after/$set_name" ] || continue
  if [ ! -d "$before/$set_name" ]; then
    echo "ONLY IN AFTER:  $set_name"
    differences=$((differences + 1))
    continue
  fi
  if [ ! -d "$after/$set_name" ]; then
    echo "ONLY IN BEFORE: $set_name"
    differences=$((differences + 1))
    continue
  fi
  checked=$((checked + 1))

  # The image is missing on both sides when the engine threw, which is also a result to compare.
  if [ -f "$before/$set_name/final_take.png" ] || [ -f "$after/$set_name/final_take.png" ]; then
    if cmp -s "$before/$set_name/final_take.png" "$after/$set_name/final_take.png"; then
      echo "same     $set_name  final_take.png"
    else
      echo "DIFFERS  $set_name  final_take.png"
      differences=$((differences + 1))
    fi
  fi
  if diff -q "$before/$set_name/report.json" "$after/$set_name/report.json" >/dev/null 2>&1; then
    echo "same     $set_name  report.json"
  else
    echo "DIFFERS  $set_name  report.json"
    diff "$before/$set_name/report.json" "$after/$set_name/report.json" | head -20
    differences=$((differences + 1))
  fi
done <<< "$set_names"

echo
if [ "$differences" -eq 0 ] && [ "$checked" -gt 0 ]; then
  echo "IDENTICAL: $checked set(s) match."
  exit 0
fi
echo "NOT IDENTICAL: $differences difference(s) in $checked set(s)."
exit 1
