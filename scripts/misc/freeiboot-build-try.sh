#!/bin/bash
cd "$HOME/FreeiBoot-master" || exit 1
export PATH="$HOME/.local/bin:$PATH"
export CROSS=arm-none-eabi-
echo "== 尝试构建 IPAD1G =="
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -40
