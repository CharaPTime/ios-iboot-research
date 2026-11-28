#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/ipad4-udiv.log"
echo "== cave(0x8f0000xx) 是否被执行 =="
grep -c '0x8f0000' "$L" || echo 0
grep -m3 '0x8f0000' "$L"
echo
echo "== 最后 20 条 iBoot 区间指令 =="
grep -E '^0xbff[0-9a-f]+:' "$L" | tail -20
