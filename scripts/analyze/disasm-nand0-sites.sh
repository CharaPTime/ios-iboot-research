#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
for a in 0x192f0 0x1dc9c 0x24390; do
  s=$(( a - 0x40 )); s=$(( s & ~1 ))
  dd if="$IMG" of=/tmp/n0.bin bs=1 skip=$s count=$((0xA0)) status=none
  echo "==================== 引用点 0x9ff$(printf '%05x' $a)（从 0x9ff$(printf '%05x' $s) 起）"
  arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/n0.bin 2>/dev/null | sed -n '7,45p'
  echo
done
