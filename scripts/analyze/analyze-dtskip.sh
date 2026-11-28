#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
echo "== 串口: $(stat -c%s "$ART/dtskip-serial.txt" 2>/dev/null) bytes =="
head -c 300 "$ART/dtskip-serial.txt" 2>/dev/null | cat -v; echo
echo "== MMIO 行数: $(grep -c 'a5-' "$ART/dtskip.log" 2>/dev/null) =="
echo "== 最后 12 个执行块 =="
grep -E '^0x[0-9a-f]+:' "$ART/dtskip.log" 2>/dev/null | tail -12
echo
echo "== 访问最多的地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/dtskip.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -10
