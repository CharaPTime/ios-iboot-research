#!/bin/bash
D=/mnt/e/iOS/iboot-build/freeiboot
echo "== openiboot 平台初始化入口（找 h2fmi 初始化调用） =="
grep -n 'h2fmi' "$D/../freeiboot/"*.c 2>/dev/null | head
echo "== 在 h2fmi.c 里找 init 序列（前 240 行）=="
sed -n '1,80p' "$D/plat-s5l8920_h2fmi.c"
