#!/bin/bash
echo "== apple_a5.c 里 PMGR 相关 =="
grep -n 'PMGR\|pmgr' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -25
