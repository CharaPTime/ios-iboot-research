#!/bin/bash
echo "== 调用 FUN_9ff13cc8（签名校验）的位置 =="
grep -nE 'bl\s+0x13cc8' /tmp/ipad2full.dis | head
echo
for ln in $(grep -nE 'bl\s+0x13cc8' /tmp/ipad2full.dis | cut -d: -f1 | head -3); do
  echo "--- 调用点前 10 行 ---"
  sed -n "$((ln-10)),$((ln+4))p" /tmp/ipad2full.dis
done
