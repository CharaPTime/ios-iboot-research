#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
git config user.name "iBoot Research"
git config user.email "research@example.com"

git add -A .
git commit -q -m "docs: merge 8 documents into 3 thematic files" || echo "(nothing to commit)"

echo "== 仓库内 md =="
git ls-files '*.md' | sed 's/^/  /'
echo
echo "== 提交 =="
git log --oneline -3
echo
echo "== 推送 =="
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -4
