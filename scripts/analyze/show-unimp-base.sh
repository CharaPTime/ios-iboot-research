#!/bin/bash
echo "== unimp 区域映射与基址 =="
grep -nE 'A5_PERIPH_BASE|unimp|memory_region_init_io\(unimp' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -12
echo
echo "== a5_unimp_write 现在的样子 =="
grep -n -A10 'static void a5_unimp_write' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -16
