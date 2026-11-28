#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
dd if="$IMG" of=/tmp/entry.bin bs=1 skip=$((0x40)) count=$((0x120)) status=none
echo "== 0x9ff00040 起 0x120 字节（ARM 模式）=="
arm-none-eabi-objdump -D -b binary -m arm /tmp/entry.bin 2>/dev/null | sed -n '7,60p'
