#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 顶层统计 =="
echo "文档: $(ls *.md 2>/dev/null | wc -l) 篇"
echo "脚本: $(ls *.sh *.py *.ps1 2>/dev/null | wc -l) 个"
echo "目录:"
ls -d */ 2>/dev/null
echo
echo "== README =="
wc -l README.md
head -12 README.md
