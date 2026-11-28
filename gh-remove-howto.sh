#!/bin/bash
# 把"操作说明"类文档移出仓库（保留在本地 _archive/）
set -e
cd /mnt/e/iOS/iboot-build || exit 1

for f in "PUSH.md" "GITHUB-STUDIO-登录步骤.md"; do
  if [ -f "$f" ]; then
    mv "$f" "_archive/$f"
    echo "  移出: $f"
  fi
done

echo
echo "== 仓库里剩下哪些 md =="
git ls-files '*.md' | sed 's/^/  /'

echo
echo "== 提交并推送（仓库现在是私有，可直接推）=="
git config user.name "iBoot Research"
git config user.email "research@example.com"
git add -A
git commit -q -m "docs: drop personal how-to notes from the repository" || echo "  (无变化)"
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -3
