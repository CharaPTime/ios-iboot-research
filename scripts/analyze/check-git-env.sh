#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== git / gh =="
command -v git && git --version | head -1
command -v gh && gh --version | head -2 || echo "(gh 未安装)"
echo
echo "== 现有 git 配置 =="
git config --global user.name 2>/dev/null || echo "(无 user.name)"
git config --global user.email 2>/dev/null || echo "(无 user.email)"
ls -a ~/.ssh 2>/dev/null | head -5 || echo "(无 ~/.ssh)"
echo
echo "== 目录大小 =="
du -sh . 2>/dev/null
for d in artifacts freeiboot un1box iboot32patcher ipad34-dump ghidra_scripts; do
  [ -d "$d" ] && echo "  $d: $(du -sh $d 2>/dev/null | cut -f1)"
done
echo
echo "== 大文件（>5MB）=="
find . -maxdepth 3 -type f -size +5M 2>/dev/null | head -10
