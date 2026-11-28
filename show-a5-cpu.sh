#!/bin/bash
echo "== apple_a5.c 的 CPU 创建 =="
grep -n 'cpu_create\|ARM_CPU\|first_cpu\|regs\[15\]' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -12
