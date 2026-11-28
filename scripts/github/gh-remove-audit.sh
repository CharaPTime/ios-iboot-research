#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
# 体检报告也是给用户看的操作文档，不是研究内容
if [ -f "仓库体检与优化建议.md" ]; then
  mv "仓库体检与优化建议.md" "_archive/"
  echo "  移出: 仓库体检与优化建议.md"
fi
git add -A
git commit -q -m "docs: move repo audit notes out of the repository" || echo "  (无变化)"
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -3
echo
echo "== 最终 md 清单 =="
git ls-files '*.md' | sed 's/^/  /'
echo
echo "== 文件总数 / 体积 =="
git ls-files | wc -l
git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1 | cut -f1
