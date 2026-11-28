#!/bin/bash
echo "== 写 PMGR 复位寄存器的函数（运行时 0xbff01840 → 文件 0x1840 偏移）=="
grep -E '^9ff018[0-9a-f][0-9a-f]:' /tmp/i4full.dis | head -20
echo
echo "== 谁调用 0x9ff01840 / 0x9ff01820 / 0x9ff01800 =="
for t in 9ff01840 9ff01820 9ff01800 9ff017f0 9ff017e0; do
  n=$(grep -cE "bl\s+0x$t" /tmp/i4full.dis)
  echo "  $t: $n 处"
  grep -E "bl\s+0x$t" /tmp/i4full.dis | head -4
done
