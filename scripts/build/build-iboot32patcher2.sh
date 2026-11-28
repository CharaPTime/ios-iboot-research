#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build/iboot32patcher
# 源码里用 <include/xxx.h>，把目录摆成 include/ 子目录
mkdir -p include
for f in arm32_defs.h finders.h functions.h iBoot32Patcher.h patchers.h rsa_result.h; do
  [ -f "$f" ] && mv -f "$f" include/ 2>/dev/null || true
done
ls include/ | head
echo "== 编译 =="
gcc -O2 -I. -o iboot32patcher iBoot32Patcher.c patchers.c finders.c functions.c -lm 2>&1 | head -20 || true
ls -l iboot32patcher 2>/dev/null || echo "(仍然失败)"
