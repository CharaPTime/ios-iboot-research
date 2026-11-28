#!/bin/bash
cd /mnt/e/iOS/iboot-build/iboot32patcher
gcc -O2 -w -I. -o iboot32patcher iBoot32Patcher.c patchers.c finders.c functions.c -lm 2>&1 | grep -E 'error|undefined' | head -15
ls -l iboot32patcher 2>/dev/null || echo "(失败)"
