#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 误删情况 =="
git status --porcelain scripts/ | head -5
echo "  删除数: $(git status --porcelain scripts/ | grep -c '^ D')"
echo
echo "== 从 git 恢复 =="
git checkout -- scripts/ 2>/dev/null || true
echo "  恢复后 scripts 下 .sh 数: $(find scripts -name '*.sh' | wc -l)"
echo
echo "== 各目录 =="
for d in scripts/*/; do
  echo "  $(basename $d): $(ls $d | wc -l)"
done
