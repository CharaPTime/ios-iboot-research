#!/bin/bash
F=/mnt/e/iOS/ipad4/iBoot.bin
echo "== 0x34400-0x34430 原字节 =="
xxd -s 0x34400 -l 48 "$F"
echo
echo "== 反汇编 =="
dd if="$F" of=/tmp/u.bin bs=1 skip=$((0x343f0)) count=$((0x40)) status=none
arm-none-eabi-objdump -D -b binary -m arm /tmp/u.bin 2>/dev/null | sed -n '7,28p'
