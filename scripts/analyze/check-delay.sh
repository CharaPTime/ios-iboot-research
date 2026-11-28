#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/step-iBoot.bin.log"
echo "== 最后的 MMIO 访问（20 条）=="
grep 'a5-' "$L" | tail -20
echo
echo "== 0x9ff18868 附近反汇编（延时函数）=="
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
dd if="$IMG" of=/tmp/dly.bin bs=1 skip=$((0x18868)) count=$((0x60)) status=none
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/dly.bin 2>/dev/null | sed -n '7,30p'
