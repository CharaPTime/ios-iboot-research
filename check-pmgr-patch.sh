#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== a5_pmgr_clock_read 是否存在 =="
grep -n "a5_pmgr_clock_read" hw/arm/apple_a5.c
echo
echo "== a5_unimp_read 的函数体 =="
sed -n '/static uint64_t a5_unimp_read/,/^}/p' hw/arm/apple_a5.c
