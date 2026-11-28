#!/bin/bash
IMG=/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin
echo "== 0x22020-0x22090 (Thumb) =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x22020)) --stop-address=$((0x22094)) "$IMG" 2>/dev/null | tail -32
