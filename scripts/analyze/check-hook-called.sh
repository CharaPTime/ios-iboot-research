#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/fk3.log"
echo "日志: $L ($(wc -l < "$L" 2>/dev/null) 行)"
echo "== 执行到我们桩（0x9ff3d3xx）的次数 =="
grep -c '0x9ff3d3' "$L" 2>/dev/null || echo 0
echo "== 前 5 条 =="
grep -m5 '0x9ff3d3' "$L" 2>/dev/null
echo
echo "== 访问 0x81000000 附近的 MMIO（假的 NAND 缓冲）=="
grep -c '8100' "$L" 2>/dev/null || echo 0
