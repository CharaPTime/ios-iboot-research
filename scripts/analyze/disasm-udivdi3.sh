#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== __udivdi3 入口附近 0x9ff2a4a0-0x9ff2a4f0 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x2a4a0)) --stop-address=$((0x2a4f0)) "$IMG" | tail -26
