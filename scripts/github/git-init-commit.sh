#!/bin/bash
# 在本地初始化 git 仓库并做首次提交（不推送）
set -e
cd /mnt/e/iOS/iboot-build

git init -q 2>/dev/null || true
git config user.name "iBoot Research"
git config user.email "research@example.com"

git add README.md README.en.md .gitignore
git add *.md
git add *.sh *.py *.ps1 2>/dev/null || true
git add ghidra_scripts freeiboot un1box iboot32patcher 2>/dev/null || true
git add artifacts/*.bin 2>/dev/null || true

echo "== 将要提交的文件数 =="
git status --porcelain | wc -l
echo
echo "== 体积 =="
git status --porcelain | awk '{print $2}' | xargs -r du -ch 2>/dev/null | tail -1

git commit -q -m "iOS iBoot research: docs, scripts, QEMU machines, real-device data" || echo "(没有变化可提交)"
echo
echo "== 提交结果 =="
git log --oneline -1
git count-objects -vH | grep -E 'size-pack|count'
