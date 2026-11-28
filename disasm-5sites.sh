#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
for a in 0x0ffb4 0x1013c 0x1022c 0x10334 0x10488; do
  s=$(( a - 0x50 )); s=$(( s & ~1 ))
  dd if="$IMG" of=/tmp/blk.bin bs=1 skip=$s count=$((0x90)) status=none
  echo "==================== 0x9ff$(printf '%05x' $a)（从 0x9ff$(printf '%05x' $s) 开始 0x90 字节）"
  arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/blk.bin 2>/dev/null | sed -n '7,40p'
  echo
done
