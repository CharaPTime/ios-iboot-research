#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
dd if="$IMG" of=/tmp/cons.bin bs=1 skip=$((0x16740)) count=$((0xE0)) status=none
echo "== 0x9ff16740 起 0xE0 字节（Thumb）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/cons.bin 2>/dev/null | sed -n '7,50p'
