#!/bin/bash
mkdir -p /mnt/e/iOS/iboot-build/artifacts
cp -f /tmp/match-armobj-arm.csv /mnt/e/iOS/iboot-build/artifacts/match-kgram-arm.csv 2>/dev/null
cp -f /tmp/match-armobj-thumb.csv /mnt/e/iOS/iboot-build/artifacts/match-kgram-thumb.csv 2>/dev/null
cp -f /tmp/str-anchors.csv /mnt/e/iOS/iboot-build/artifacts/str-anchors.csv 2>/dev/null
cp -f /tmp/phase-a4.log /mnt/e/iOS/iboot-build/artifacts/tests-linux.log 2>/dev/null
ls -l /mnt/e/iOS/iboot-build/artifacts
echo "--- anchors ---"
cat /mnt/e/iOS/iboot-build/artifacts/str-anchors.csv 2>/dev/null | head -8
