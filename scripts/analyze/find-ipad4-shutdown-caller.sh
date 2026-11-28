#!/bin/bash
F=/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin
echo "== 全量反汇编（Thumb，vma 0x9ff00000）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb --adjust-vma=0x9ff00000 "$F" > /tmp/i4full.dis 2>/dev/null
wc -l /tmp/i4full.dis
echo
echo "== 谁调用 0x9ff21b00 / 0x9ff21b08 =="
grep -nE 'bl\s+0x9ff21b0[08]' /tmp/i4full.dis | head -10
echo
echo "== 0x9ff21a80-0x9ff21b00 反汇编 =="
grep -E '^9ff21a[8-9a-f][0-9a-f]:' /tmp/i4full.dis | head -30
