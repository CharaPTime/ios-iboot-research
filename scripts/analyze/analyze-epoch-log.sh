#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
L="$ART/epoch-mmio.log"
echo "== 行数: $(wc -l < "$L") =="
echo "== 串口: $(stat -c%s "$ART/epoch-serial.txt" 2>/dev/null) bytes =="
head -c 300 "$ART/epoch-serial.txt" 2>/dev/null | cat -v
echo
echo "== 访问最多的 20 个地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$L" | awk '{print $2}' | sort | uniq -c | sort -rn | head -20
echo
echo "== 地址区段分布（高 12 位）=="
grep -oE '(read|write) +[0-9a-f]+' "$L" | awk '{print substr($2,1,4)}' | sort | uniq -c | sort -rn | head -12
echo
echo "== 尾部 8 行 =="
tail -8 "$L"
