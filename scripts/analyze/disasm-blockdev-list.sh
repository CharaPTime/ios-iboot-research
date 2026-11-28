#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
for a in 0x0ffb4 0x1013c 0x1022c; do
  echo "== 0x9ff${a#0x} 附近（含链表头引用）=="
  s=$((a-24)); e=$((a+40))
  dd if="$IMG" of=/tmp/f.bin bs=1 skip=$s count=$((e-s)) status=none
  arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/f.bin 2>/dev/null | tail -22
  echo
done
