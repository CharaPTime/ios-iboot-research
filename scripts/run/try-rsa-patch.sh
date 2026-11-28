#!/bin/bash
cd /mnt/e/iOS/iboot-build/iboot32patcher
A=/mnt/e/iOS/iboot-build/artifacts
I=/mnt/e/iOS/ipad2-4.3/out

echo "== 试打 --rsa --debug 于解密后的 payload =="
./iboot32patcher "$I/iBoot.bin" /tmp/iboot_patched.bin --rsa --debug 2>&1 | head -12
echo "退出码: $?"
ls -l /tmp/iboot_patched.bin 2>/dev/null || echo "(无输出文件)"

echo
echo "== 目录里有哪些 iBoot 文件 =="
ls -l "$I" | head -10
