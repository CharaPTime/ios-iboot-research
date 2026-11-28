#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== 二进制里是否有我们的寄存器名 =="
strings build/qemu-system-arm | grep -c APPLE_AMC
echo
echo "== cp_regs 表在哪里被注册 =="
grep -rn "define_arm_cp_regs(cpu, cp_regs)" target/arm/*.c target/arm/tcg/*.c 2>/dev/null | head
echo
echo "== 表定义位置 =="
grep -rn "ARMCPRegInfo cp_regs\[\]" target/arm/*.c target/arm/tcg/*.c 2>/dev/null | head
echo
echo "== 是否有其它 cp_regs 定义（可能改错了文件）=="
grep -rln "ARMCPRegInfo cp_regs" target/arm/ | head
