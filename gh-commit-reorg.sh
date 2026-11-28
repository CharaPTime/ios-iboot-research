#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
git config user.name "iBoot Research"
git config user.email "research@example.com"
git add -A
git commit -q -m "refactor: reorganize repo into docs/tools/scripts/analysis/ghidra/data" || echo "  (无变化)"
echo "== 文件数 / 体积 =="
echo "  $(git ls-files | wc -l) 个, $(git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1 | cut -f1) 字节"
echo
echo "== 推送 =="
timeout 400 git -c credential.helper= push origin main 2>&1 | tail -4
