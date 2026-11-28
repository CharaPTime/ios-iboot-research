#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
cd "$HOME/tools" || exit 1
OUT='ghidra_11.3.2_PUBLIC_20250415.zip'
if ls -l "$OUT" >/dev/null 2>&1; then
  sz=$(stat -c%s "$OUT")
  printf '当前: %.1f MB / 425 MB\n' "$(echo "$sz/1048576" | bc -l)"
  pgrep -f "curl.*$OUT" > /dev/null && echo "仍在下载" || echo "下载进程已结束"
else
  echo "文件不存在"
fi
tail -c 200 ghidra-dl.log 2>/dev/null | tr '\r' '\n' | tail -2
