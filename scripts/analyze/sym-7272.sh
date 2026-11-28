#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 0x7272 所在函数 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | awk '{a=strtonum("0x"$1); if (a<=0x7272) last=$0; if (a>0x7272 && !p) {print "  before:", last; print "  after :", $0; p=1}}'
echo
echo "== 0x7260-0x7290 反汇编 =="
arm-none-eabi-objdump -d --start-address=0x7250 --stop-address=0x72a0 "$E" 2>/dev/null | tail -25
