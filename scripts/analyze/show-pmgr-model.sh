#!/bin/bash
echo "== PMGR 读写实现 =="
grep -n -A22 'static uint64_t a5_pmgr_read' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -30
echo "-----"
grep -n -A18 'static void a5_pmgr_write' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -24
