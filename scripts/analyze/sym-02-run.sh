#!/bin/bash
# Phase S1: try matching our iOS 9 LLB objects (thumb build) against the real
# iPad2 iOS 4.3 iBoot binary, in both ARM and Thumb decode modes.
cd "$HOME/iboot" || exit 1
BIN=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
OBJ=build-fw/build/ipad2-LLB-DEBUG
for mode in arm thumb; do
  echo "########## target decode mode: $mode"
  python3 /mnt/e/iOS/iboot-build/sym-match.py "$BIN" "$mode" "$OBJ" "/tmp/match-$mode.csv" 0x9FF00000 2>&1 | tail -3
  echo "--- top matches ---"
  head -1 "/tmp/match-$mode.csv"
  awk -F, 'NR>1 && $4 != "-" {print}' "/tmp/match-$mode.csv" | head -12
done
