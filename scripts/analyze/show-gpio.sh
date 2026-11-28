#!/bin/bash
echo "== apple_a5.c 的 IRQ 常量与 gpio 用法 =="
grep -n 'A5_UART0_IRQ\|gpio_in\|qemu_irq' ~/qemu-8.2.0/hw/arm/apple_a5.c | head -20
echo
echo "== aic 的输入接口 =="
grep -n 'gpio_in\|qemu_irq\|irq\[' ~/qemu-8.2.0/hw/intc/apple_a5_aic.c | head -20
