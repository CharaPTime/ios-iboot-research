#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/fb.log"
echo "== 第一个 0x4xxx 块之前的 30 行 =="
grep -n -m1 -E '^0x4[0-9a-f]+:' "$L" | cut -d: -f1 | while read n; do
  sed -n "$((n-30)),$((n+2))p" "$L"
done
