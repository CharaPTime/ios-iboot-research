#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 根目录还剩哪些 .py（98 个左右）=="
ls *.py 2>/dev/null | head -12
echo "  ... 共 $(ls *.py 2>/dev/null | wc -l) 个"
echo
echo "== 根目录还剩哪些 .sh =="
ls *.sh 2>/dev/null
echo
echo "== scripts/INDEX.md 开头 =="
head -28 scripts/INDEX.md
