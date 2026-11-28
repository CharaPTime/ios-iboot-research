#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== docs/ =="
ls -lh docs/ | awk 'NR>1 {printf "  %-32s %s\n", $9, $5}'
echo
echo "== 根目录 md =="
ls -1 *.md 2>/dev/null
echo
echo "== _archive 数量 =="
ls _archive/*.md 2>/dev/null | wc -l
echo
echo "== 行数统计（合并后）=="
wc -l docs/*.md | tail -9
