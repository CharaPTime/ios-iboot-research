#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/fb.log"
echo "== 最后 40 个不同的翻译块起始地址 =="
grep -oE '^0x[0-9a-f]+:' "$L" | sort -u | tail -40
echo
echo "== 第一个落在 0x4xxx 的块前 20 行 =="
grep -n -m1 -E '^0x4[0-9a-f]+:' "$L" | cut -d: -f1 | while read n; do
  sed -n "$((n-24)),$((n+4))p" "$L"
done
