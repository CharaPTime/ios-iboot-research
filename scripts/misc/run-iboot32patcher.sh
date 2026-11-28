#!/bin/bash
cd /mnt/e/iOS/iboot-build/iboot32patcher
echo "== 用法 =="
./iboot32patcher 2>&1 | head -30
echo
echo "== 可用的补丁开关（源码里 argv 解析）=="
grep -oE '"-{1,2}[a-zA-Z0-9_]+"' iBoot32Patcher.c | sort -u | head -25
