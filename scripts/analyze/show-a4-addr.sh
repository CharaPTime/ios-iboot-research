#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== plat-a4 里的硬件基址 =="
grep -rnE '#define\s+\w*(UART|CLOCK|GPIO|I2C|FMI|DMA|AES|CHIPID|PMU|TIMER)\w*_BASE' plat-a4/includes/ plat-a4/*.c 2>/dev/null | head -25
echo
echo "== plat-a4/hardware 目录 =="
ls plat-a4/includes/hardware/ 2>/dev/null
