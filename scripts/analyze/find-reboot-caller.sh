#!/bin/bash
echo "== 调用 0x9ff0182c 的位置 =="
grep -nE 'bl\s+0x9ff0182c' /tmp/i4full.dis
echo
echo "== 调用点上下文（前后 12 行）=="
L=$(grep -nE 'bl\s+0x9ff0182c' /tmp/i4full.dis | cut -d: -f1 | head -1)
sed -n "$((L-12)),$((L+4))p" /tmp/i4full.dis
