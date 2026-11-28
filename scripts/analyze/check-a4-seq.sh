#!/bin/bash
D=/mnt/e/iOS/iboot-build/freeiboot
echo "== plat-a4/h2fmi.c 是否用 sequencer / 0xC0000 / 0x40000 =="
grep -nE '0xC0000|SEQ|sequencer|0x40000|FMC_' "$D/plat-a4_h2fmi.c" | head -20
echo
echo "== plat-a4/h2fmi.c 的寄存器宏 =="
grep -nE 'define (H2FMI|FMI|FMC|SEQ)[A-Z0-9_]*\(' "$D/plat-a4_h2fmi.c" | head -20
