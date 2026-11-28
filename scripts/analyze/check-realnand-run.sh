#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/ipad4-realnand.log"
echo "== 是否走到 panic(0xbff2208c) / reboot(0xbff0182c) =="
grep -c '0xbff2208c' "$L" || true
grep -c '0xbff0182c' "$L" || true
echo
echo "== 最后 20 个不同的 TB 地址 =="
grep -oE '^0x[0-9a-f]+:' "$L" | sort -u | tail -12
echo
echo "== 是否在循环（同地址重复次数最多的 5 个）=="
grep -oE '^0x[0-9a-f]+:' "$L" | sort | uniq -c | sort -rn | head -5
