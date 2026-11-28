#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff17540-0x9ff175c0（引用 miu_init / Epoch Mismatch 的地方）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x17540)) --stop-address=$((0x175c0)) "$IMG" | tail -36
echo
echo "== 谁调用 0x17540 所在函数（往回找序言）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x174e0)) --stop-address=$((0x17548)) "$IMG" | tail -24
