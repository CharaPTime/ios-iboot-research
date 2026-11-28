#!/bin/bash
IMG=/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin
echo "== 0x34410-0x34470 (__udivdi3 入口与除零分支) =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x34410)) --stop-address=$((0x34470)) "$IMG" 2>/dev/null | tail -28
