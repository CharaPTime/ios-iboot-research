#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 顶层结构 =="
ls -d */ 2>/dev/null
echo
echo "== 各目录规模 =="
for d in docs tools scripts data analysis ghidra; do
  [ -d "$d" ] && echo "  $d/: $(find $d -type f | wc -l) 个文件"
done
echo
echo "== 根目录剩余文件 =="
ls -1 *.* 2>/dev/null | head -12
echo
echo "== scripts 分组 =="
for d in scripts/*/; do
  printf "  %-12s %4d\n" "$(basename $d)" "$(ls $d | wc -l)"
done
echo
echo "== docs =="
for f in docs/*.md; do
  printf "  %-38s %5s 行\n" "$(basename $f)" "$(wc -l < $f)"
done
echo
echo "== .gitignore 是否需要补路径 =="
grep -n 'ipad34-dump\|artifacts\|ghidra_scripts' .gitignore
