#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/ipad4-rsa.log"
echo "== 最后 20 条指令（任意地址）=="
grep -E '^0x[0-9a-f]+:' "$L" | tail -20
echo
echo "== 最后 10 条 iBoot 区间（0x9ff/0xbff）的指令 =="
grep -E '^0x(9ff|bff)[0-9a-f]+:' "$L" | tail -10
