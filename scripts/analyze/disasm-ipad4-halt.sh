#!/bin/bash
F=/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin
echo "== 0x21b00-0x21b30（halt 附近，文件偏移 = 运行时 - 0xBFF00000 + 0x9FF00000 的低位）=="
dd if="$F" of=/tmp/h.bin bs=1 skip=$((0x21b00)) count=$((0x40)) status=none
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/h.bin 2>/dev/null | sed -n '7,30p'
echo
echo "== 往上找函数入口（0x21a00 起）=="
dd if="$F" of=/tmp/h2.bin bs=1 skip=$((0x21a60)) count=$((0xB0)) status=none
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/h2.bin 2>/dev/null | sed -n '7,50p'
