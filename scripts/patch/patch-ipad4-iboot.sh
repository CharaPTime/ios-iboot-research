#!/bin/bash
# 对 iPad 4 (6.1.3) 的 iBoot 打 --rsa --debug 补丁
set -e
cd /mnt/e/iOS/iboot-build/iboot32patcher
P=/mnt/e/iOS/iboot-build/artifacts
SRC="$HOME/ipsw/ipad4/iBoot.bin"

ls -l "$SRC"
echo "== 版本与魔数 =="
xxd -l 16 "$SRC"

echo
echo "== 打补丁 --rsa --debug =="
./iboot32patcher "$SRC" "$P/iBoot4_rsa_debug.bin" --rsa --debug 2>&1 | head -25
echo "退出码: $?"
ls -l "$P/iBoot4_rsa_debug.bin" 2>/dev/null || echo "(无输出)"
