#!/bin/bash
echo "== AIC 定时器相关代码 =="
grep -n 'TMR\|timer\|0x2018\|0x2014\|0x2010' ~/qemu-8.2.0/hw/intc/apple_a5_aic.c | head -25
