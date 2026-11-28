#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== target/arm 下 cp_regs 的引用 =="
grep -rn "cp_regs" target/arm/ --include=*.c | head -20
echo
echo "== 我们改的文件里表的名字 =="
grep -n "ARMCPRegInfo.*\[\]" target/arm/helper.c | head
