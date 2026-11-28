#!/bin/bash
# 后台下载 Ghidra 11.3.2（425 MB），走 gh-proxy
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
mkdir -p "$HOME/tools"
cd "$HOME/tools" || exit 1
URL='https://gh-proxy.com/https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_11.3.2_build/ghidra_11.3.2_PUBLIC_20250415.zip'
OUT='ghidra_11.3.2_PUBLIC_20250415.zip'
if pgrep -f "curl.*$OUT" > /dev/null; then
  echo "已在下载"
else
  nohup curl -L --retry 3 -C - -m 7200 -x "$PROXY" -A 'Mozilla/5.0' -o "$OUT" "$URL" > ghidra-dl.log 2>&1 &
  echo "已启动 pid=$!"
fi
sleep 20
ls -l "$OUT" 2>/dev/null | awk '{printf "%.1f MB\n", $5/1048576}'
