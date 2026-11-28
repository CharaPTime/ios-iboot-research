#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build/iboot32patcher
echo "== main 用法 =="
grep -n -A20 'int main' iBoot32Patcher.c | head -30
echo
echo "== 编译 =="
gcc -O2 -I. -o iboot32patcher iBoot32Patcher.c patchers.c finders.c functions.c -lm 2>&1 | head -20 || true
ls -l iboot32patcher 2>/dev/null || echo "(编译失败)"
