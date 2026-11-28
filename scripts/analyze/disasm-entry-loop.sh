#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
dd if="$IMG" of=/tmp/f2.bin bs=1 skip=$((0x16760)) count=$((0xA0)) status=none
echo "== 0x9ff16760 起（Thumb）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/f2.bin 2>/dev/null | sed -n '7,45p'
