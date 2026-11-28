#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/ipad4-cp15.log"
echo "== 第一次执行到 0xbff22000（panic 入口）前后的 TB =="
N=$(grep -n '^0xbff2200[0-9a-f]:' "$L" | head -1 | cut -d: -f1)
if [ -n "$N" ]; then
  sed -n "$((N-20)),$((N+4))p" "$L"
else
  echo "没有 0xbff22000，找 0xbff220"
  grep -n '0xbff220[0-9a-f][0-9a-f]:' "$L" | head -3
fi
