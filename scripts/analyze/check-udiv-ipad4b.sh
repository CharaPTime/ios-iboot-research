#!/bin/bash
F="$HOME/ipsw/ipad4/iBoot.bin"
ls -l "$F"
echo "== 0x343f0-0x34430 原字节 =="
xxd -s 0x343f0 -l 64 "$F"
echo
echo "== 反汇编 =="
dd if="$F" of=/tmp/u.bin bs=1 skip=$((0x343f0)) count=$((0x40)) status=none
arm-none-eabi-objdump -D -b binary -m arm /tmp/u.bin 2>/dev/null | sed -n '7,28p'
