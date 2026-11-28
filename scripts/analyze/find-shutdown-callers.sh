#!/bin/bash
echo "== 调用 FUN_9ff16b7c 的位置 =="
grep -nE 'bl\s+0x16b7c' /tmp/ipad2full.dis | head -10
echo
echo "== 附近指令（判断是不是错误分支）=="
for ln in $(grep -nE 'bl\s+0x16b7c' /tmp/ipad2full.dis | cut -d: -f1 | head -3); do
  sed -n "$((ln-6)),$((ln+1))p" /tmp/ipad2full.dis
  echo "---"
done
