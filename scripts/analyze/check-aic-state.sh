#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
echo "== EIR 写处理现状 =="
grep -n "EIR" hw/intc/apple_a5_aic.c | head -20
echo
echo "== glb_cfg 初始化 =="
grep -n "glb_cfg = " hw/intc/apple_a5_aic.c
