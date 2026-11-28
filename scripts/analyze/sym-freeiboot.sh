#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 0xd14 / 0xd36 附近的符号 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | awk '
/^[0-9a-f]+ [tTwW]/ {
  a = strtonum("0x" $1);
  if (a <= 0xd36) last = $0;
  if (a > 0xd36 && !printed) { print "  before: " last; print "  after : " $0; printed=1 }
}' | head
echo
echo "== addr2line =="
arm-none-eabi-addr2line -f -e "$E" 0xd14 0xd36 2>/dev/null
echo
echo "== 符号表里前 20 个函数 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | grep -E ' [tT] ' | head -20
