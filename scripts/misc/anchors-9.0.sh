#!/bin/bash
D="$HOME/ipsw/dec"
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

echo "########## LLB 9.0"
python3 /mnt/e/iOS/iboot-build/str-anchor9.py "$D/LLB.k93.9.0.bin" 0x34000000 \
  "$HOME/iboot/build-rel/build/ipad2-LLB-RELEASE" \
  "$HOME/iboot/build-rel/build/lib-armv7-thumb-RELEASE" \
  --out "$ART/LLB9.anchors.csv"

echo
echo "########## iBoot 9.0"
python3 /mnt/e/iOS/iboot-build/str-anchor9.py "$D/iBoot.k93.9.0.bin" 0x9FF00000 \
  "$HOME/iboot/build-iboot/build/ipad2-iBoot-DEBUG" \
  "$HOME/iboot/build-iboot/build/lib-armv7-thumb-DEBUG" \
  --out "$ART/iBoot9.anchors.csv"
