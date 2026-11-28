#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 0xedb2 所在函数 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | awk '{a=strtonum("0x"$1); if (a<=0xedb2) last=$0; if (a>0xedb2 && !p) {print "  before:", last; print "  after :", $0; p=1}}'
echo
echo "== panic / assert 相关符号 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | grep -iwE 'panic|abort|fatal|EndlessLoop|Reboot' | head
