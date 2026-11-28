#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 0x5f0 附近的符号 =="
arm-none-eabi-addr2line -f -e "$E" 0x5f0 0x5e0 0x600 0x610 2>/dev/null
echo
echo "== 符号表中 0x4xx-0x700 的函数 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | awk '{a=strtonum("0x"$1); if (a>=0x400 && a<=0x700) print}'
