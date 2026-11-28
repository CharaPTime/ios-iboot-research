#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/ipad4-cp15.log"
echo "== 日志里第一次出现 0xbff21b08 附近的上下文 =="
grep -n '0xbff21b0[0-9a-f]' "$L" | head -5
echo
N=$(grep -n '0xbff21b08' "$L" | head -1 | cut -d: -f1)
if [ -n "$N" ]; then
  sed -n "$((N-24)),$((N+6))p" "$L"
else
  echo "日志里没有 0xbff21b08，改看 0xbff21b"
  grep -n '0xbff21b' "$L" | head -5
fi
