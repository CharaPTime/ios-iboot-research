#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/ipad4-rsa.log"
echo "== 第一个 0x0000xxxx 低地址块之前的 24 行 =="
grep -n -m1 -E '^0x0000[0-9a-f]{4}:' "$L" | cut -d: -f1 | while read n; do
  sed -n "$((n-24)),$((n+2))p" "$L"
done
