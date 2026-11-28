#!/bin/bash
echo "== apple_a5.c 里 UART 的实例化 =="
sed -n '345,365p' ~/qemu-8.2.0/hw/arm/apple_a5.c
echo
echo "== UART 设备类型名 =="
grep -n 'TYPE_APPLE_A5_UART\|DEFINE_PROP' ~/qemu-8.2.0/hw/char/apple_a5_uart.c | head -8
echo
echo "== meson 里的设备列表 =="
grep -n 'apple_a5' ~/qemu-8.2.0/hw/arm/meson.build ~/qemu-8.2.0/hw/char/meson.build ~/qemu-8.2.0/hw/misc/meson.build ~/qemu-8.2.0/hw/intc/meson.build 2>/dev/null
