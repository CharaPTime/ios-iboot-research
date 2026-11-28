#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
L="$ART/ipad4.log"
echo "== 行数: $(wc -l < "$L") =="
echo "== 地址范围 =="
grep -oE '(read|write) +[0-9a-f]+' "$L" | awk '{print strtonum("0x"$2)}' | sort -n | awk 'NR==1{min=$1} {max=$1; n++} END{printf "  min=0x%x max=0x%x 共%d次\n", min, max, n}'
echo
echo "== 按高字节分组（前 15）=="
grep -oE '(read|write) +[0-9a-f]+' "$L" | awk '{a=$2; printf "%s00000\n", substr(a,1,1)}' | sort | uniq -c | sort -rn | head -15
echo
echo "== 0x00 段的访问（前 10）=="
grep -E 'read  0000[0-9a-f]{4}' "$L" | head -10
echo
echo "== 是否有连续递增模式 =="
grep -oE 'read  [0-9a-f]+' "$L" | awk '{print $2}' | tail -20
