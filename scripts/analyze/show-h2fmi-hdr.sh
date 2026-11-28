#!/bin/bash
D=/mnt/e/iOS/iboot-build/freeiboot
echo "===== h2fmi.h（寄存器宏）====="
cat "$D/plat-s5l8920_includes_h2fmi.h"
echo
echo "===== hardware/h2fmi.h ====="
cat "$D/plat-s5l8920_includes_hardware_h2fmi.h"
