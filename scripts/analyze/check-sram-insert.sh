#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== SRAM 代码位置 =="
grep -n "a6x.sram" -B4 -A4 hw/arm/apple_a5.c
echo
echo "== catch-all 与 SRAM 的添加顺序 =="
grep -n "memory_region_add_subregion(sysmem" hw/arm/apple_a5.c
