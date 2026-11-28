#!/bin/bash
echo "== AIC read 处理（含 TMR_CNT） =="
sed -n '145,175p' ~/qemu-8.2.0/hw/intc/apple_a5_aic.c
echo
echo "== 定时器字段 =="
sed -n '46,70p' ~/qemu-8.2.0/hw/intc/apple_a5_aic.c
