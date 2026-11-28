#!/bin/bash
IMG=/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin
echo "== 0x34480-0x34560 (Thumb) =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x34480)) --stop-address=$((0x34560)) "$IMG" 2>/dev/null | tail -40
