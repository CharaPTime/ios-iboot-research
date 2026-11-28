#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
echo "== 异常 =="
grep -oE 'Taking exception [0-9]+ \[[^]]+\]' "$A/ipad4-rsa.log" | sort | uniq -c
grep -A3 'Taking exception' "$A/ipad4-rsa.log" | tail -8
echo
echo "== 异常前最后的正常块（找 0x6308 之前的跳转来源）=="
grep -n -m1 -E '^0x0000630[0-9a-f]:' "$A/ipad4-rsa.log" | cut -d: -f1 | while read n; do
  sed -n "$((n-16)),$((n+2))p" "$A/ipad4-rsa.log"
done
