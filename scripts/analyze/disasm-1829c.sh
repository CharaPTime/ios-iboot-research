#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff1829c 函数 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x1829c)) --stop-address=$((0x182f0)) "$IMG" | tail -30
echo
echo "== 0x9ff182ec（另一个被反复调用的）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x182ec)) --stop-address=$((0x18330)) "$IMG" | tail -22
