#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== 机器定义与 realize 开头 =="
grep -n "MACHINE_TYPE_NAME\|static void apple_a5_init\|mc->\|cpu = \|qdev_new(\"cortex" hw/arm/apple_a5.c | head -30
echo
echo "== realize 里 CPU 创建部分 =="
sed -n '/static void apple_a5_init/,/^}/p' hw/arm/apple_a5.c | head -60
