#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build
git config user.name "iBoot Research"
git config user.email "research@example.com"
git add README.md README.en.md PUSH.md SPONSOR.md .github/FUNDING.yml .gitignore
git commit -q -m "docs: English README, push guide, sponsorship guide" || echo "(nothing to commit)"
echo "== 最近提交 =="
git log --oneline -3
echo
echo "== 已跟踪文件数 =="
git ls-files | wc -l
echo "== 关键文件是否在仓库里 =="
for f in README.md README.en.md PUSH.md SPONSOR.md .github/FUNDING.yml .gitignore; do
  git ls-files --error-unmatch "$f" > /dev/null 2>&1 && echo "  ✅ $f" || echo "  ❌ $f"
done
