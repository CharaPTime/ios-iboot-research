#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 发除法的函数 0x9ff091c0-0x9ff092a0 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x91c0)) --stop-address=$((0x92a0)) "$IMG" | tail -52
