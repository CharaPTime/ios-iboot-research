#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
GH="https://gh-proxy.com/https://github.com"

echo "== 抓 Ghidra releases/latest 页面 =="
curl -sL -m 120 -x "$PROXY" -A 'Mozilla/5.0' "$GH/NationalSecurityAgency/ghidra/releases/latest" -o /tmp/gh.html
echo "size=$(stat -c%s /tmp/gh.html)"
grep -oE 'href="[^"]*ghidra_[0-9.]+_PUBLIC_[0-9]+\.zip"' /tmp/gh.html | head -5
echo "--- 或从 expanded_assets 里找 ---"
grep -oE '/NationalSecurityAgency/ghidra/releases/download/[^"]+\.zip' /tmp/gh.html | sort -u | head -5
