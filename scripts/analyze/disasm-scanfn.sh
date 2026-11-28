#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff10250-0x9ff10340（扫描循环所在函数）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x10250)) --stop-address=$((0x10340)) "$IMG" | tail -50
