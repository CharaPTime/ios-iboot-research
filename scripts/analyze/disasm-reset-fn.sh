#!/bin/bash
echo "== 0x9ff01834-0x9ff0187c 反汇编 =="
grep -E '^9ff018[3-7][0-9a-f]:' /tmp/i4full.dis | head -30
echo
echo "== 谁 bl 到 0x9ff0182c / 0x9ff01834 / 0x9ff01844 =="
for t in 9ff0182c 9ff01834 9ff01844 9ff01850; do
  echo "  $t: $(grep -cE "bl\s+0x$t" /tmp/i4full.dis) 处"
done
echo
echo "== 这个函数之前最近的 push {..lr}（找入口）=="
awk '/^9ff01[0-9a-f]{3}:/ { if ($0 ~ /push/) print }' /tmp/i4full.dis | tail -8
