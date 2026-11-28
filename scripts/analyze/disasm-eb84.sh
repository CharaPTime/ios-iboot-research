#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
dd if="$IMG" of=/tmp/eb84.bin bs=1 skip=$((0xeb84)) count=$((0x70)) status=none
echo "== 0x9ff0eb84 起（延时相关）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/eb84.bin 2>/dev/null | sed -n '7,45p'
