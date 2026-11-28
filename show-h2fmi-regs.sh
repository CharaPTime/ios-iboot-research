#!/bin/bash
D=/mnt/e/iOS/iboot-build/freeiboot
echo "== 寄存器宏（H2FMI_UNKREG*） =="
grep -nE 'define\s+H2FMI_UNKREG|define\s+H2FMI_.*BASE|define\s+H2FMI_.*REG' "$D/plat-s5l8920_h2fmi.c" "$D/plat-s5l8920_includes_h2fmi.h" 2>/dev/null | head -25
echo
echo "== h2fmi_init 相关 =="
grep -n 'h2fmi_init\|h2fmi_setup\|int h2fmi' "$D/plat-s5l8920_h2fmi.c" | head -15
