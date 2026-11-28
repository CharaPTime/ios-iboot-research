#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== 相关函数定义位置 =="
grep -rn "arm_cpu_do_transaction_failed" target/arm/ --include=*.c | head -5
grep -rn "arm_cpu_do_unaligned_access" target/arm/ --include=*.c | head -5
grep -rn "bool arm_cpu_tlb_fill" target/arm/ --include=*.c | head -5
