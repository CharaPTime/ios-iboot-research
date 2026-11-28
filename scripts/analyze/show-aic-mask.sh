#!/bin/bash
echo "== AIC 里的 MASK / EIR 相关代码 =="
grep -n 'MASK\|EIR\|0x4180\|0x4100' ~/qemu-8.2.0/hw/intc/apple_a5_aic.c | head -30
echo
echo "== 文件行数 =="
wc -l ~/qemu-8.2.0/hw/intc/apple_a5_aic.c
