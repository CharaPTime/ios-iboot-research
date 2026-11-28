#!/bin/bash
# 提交并推送简化后的仓库
set -e
cd /mnt/e/iOS/iboot-build || exit 1

# .gitignore 加上 _archive 与 token
grep -q '^_archive/' .gitignore || printf '\n# 合并前的原始文档（本地保留，不进仓库）\n_archive/\n\n# 凭据\n.gh_token\n.gh_login\n' >> .gitignore

git config user.name "iBoot Research"
git config user.email "research@example.com"

# 删除已合并的旧 md（git rm 会记录删除）
git ls-files '*.md' | grep -v -E '^(README|README\.en|PUSH|SPONSOR|THIRD_PARTY|GITHUB-STUDIO)' | xargs -r git rm -q --cached 2>/dev/null || true

git add -A docs .gitignore README.md README.en.md consolidate-docs.py

git commit -q -m "docs: consolidate 118 markdown files into 8 thematic documents" || echo "(nothing to commit)"

echo "== 提交 =="
git log --oneline -3
echo
echo "== 仓库内 md 数量 =="
git ls-files '*.md' | wc -l
git ls-files '*.md'
echo
echo "== 推送 =="
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -6
