#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== 已生成的产物 =="
ls -l ipad_1g_openiboot* 2>/dev/null || echo "(无)"
ls -l mk8900image/ 2>/dev/null | head
echo
echo "== mk8900image 链接错误详情 =="
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q mk8900image/mk8900image 2>&1 | tail -20
