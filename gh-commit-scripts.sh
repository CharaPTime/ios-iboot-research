#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1

echo "== 根目录还剩什么 =="
ls *.sh 2>/dev/null | wc -l
ls -d */ 2>/dev/null

echo
echo "== scripts/ 结构 =="
for d in scripts/*/; do
  echo "  $(basename $d): $(ls $d | wc -l) 个"
done

echo
echo "== 提交并推送 =="
git config user.name "iBoot Research"
git config user.email "research@example.com"
git add -A
git commit -q -m "chore: group 561 one-off shell scripts under scripts/ with an index" || echo "  (无变化)"
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -3

echo
echo "== 最终统计 =="
echo "  文件总数: $(git ls-files | wc -l)"
echo "  根目录文件: $(git ls-files | grep -v / | wc -l)"
echo "  体积: $(git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1 | cut -f1) 字节"
