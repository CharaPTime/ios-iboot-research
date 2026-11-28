#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
git config user.name "iBoot Research"
git config user.email "research@example.com"

# 暂停跟踪所有已移动的旧文件（-A 会记录删除）
git add -A .

echo "== 暂存区里的删除数 =="
git status --porcelain | grep -c '^D' || true

git commit -q -m "docs: drop the 118 loose markdown files now merged into docs/" || echo "(nothing to commit)"

echo "== 仓库内 md 数量 =="
git ls-files '*.md' | wc -l
git ls-files '*.md'

echo
echo "== 推送 =="
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -5
