#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== 源码里出现 0x4F4 / 4f4 的地方 =="
grep -rniE '0x4f4|4f40' --include="*.sx" --include="*.c" --include="*.h" . | head -10
echo
echo "== entry.sx 里的跳转/加载 =="
grep -nE 'bx|blx|ldr.*pc|OpenIBootLoad|_start' arch-arm/entry.sx | head -25
