#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build
git config user.name "iBoot Research"
git config user.email "research@example.com"

# 1) 把 GPL 第三方源码移出 git 跟踪（文件仍保留在磁盘）
git rm -r --cached -q freeiboot un1box iboot32patcher 2>/dev/null || true

# 2) 加入新文件
git add LICENSE THIRD_PARTY.md fetch-references.py .gitignore README.md README.en.md PUSH.md SPONSOR.md .github/FUNDING.yml

git commit -q -m "licensing: MIT for original work, exclude GPL references, add sponsor badges" || echo "(nothing to commit)"

echo "== 提交历史 =="
git log --oneline
echo
echo "== 跟踪文件数 / 体积 =="
git ls-files | wc -l
git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1
echo
echo "== 确认 GPL 目录已不在跟踪列表 =="
for d in freeiboot un1box iboot32patcher; do
  n=$(git ls-files "$d" | wc -l)
  echo "  $d: $n 个文件被跟踪（应为 0）"
done
