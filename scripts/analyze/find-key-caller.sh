#!/bin/bash
echo "== 调用 FUN_9ff167b8(key 搜索) 的位置 =="
grep -nE 'bl\s+0x167b8' /tmp/ipad2full.dis | head
echo
for ln in $(grep -nE 'bl\s+0x167b8' /tmp/ipad2full.dis | cut -d: -f1 | head -4); do
  echo "--- 调用点附近 ---"
  sed -n "$((ln-8)),$((ln+6))p" /tmp/ipad2full.dis
done
