#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
grep -n "arm_deliver_fault" target/arm/tcg/tlb_helper.c | head
echo "---- 定义附近 ----"
grep -n -A3 "^static void arm_deliver_fault" target/arm/tcg/tlb_helper.c | head -12
