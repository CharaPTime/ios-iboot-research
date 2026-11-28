#!/bin/bash
echo "== 调用 0x9ff16740（syscfg 条目读取器）的位置 =="
grep -nE 'bl\s+0x16740' /tmp/ipad2full.dis | head
echo
for ln in $(grep -nE 'bl\s+0x16740' /tmp/ipad2full.dis | cut -d: -f1 | head -4); do
  echo "--- 调用点附近 ---"
  sed -n "$((ln-4)),$((ln+8))p" /tmp/ipad2full.dis
done
