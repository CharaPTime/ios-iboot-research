#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
for a in 0xc658 0xc7bc; do
  s=$(( a - 0x30 )); s=$(( s & ~1 ))
  dd if="$IMG" of=/tmp/nx.bin bs=1 skip=$s count=$((0x80)) status=none
  echo "==================== 0x9ff$(printf '%05x' $a) 附近（从 0x9ff$(printf '%05x' $s) 起）"
  arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/nx.bin 2>/dev/null | sed -n '7,36p'
  echo
done
