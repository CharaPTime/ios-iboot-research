#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff01550-0x9ff015b0（引用 platform_irq 的 panic 点）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x1550)) --stop-address=$((0x15b0)) "$IMG" | tail -30
