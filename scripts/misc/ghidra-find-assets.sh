#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
GH="https://gh-proxy.com/https://github.com"

TAG=$(grep -oE '/releases/tag/[A-Za-z0-9_.-]+' /tmp/gh.html | head -1 | sed 's#.*/tag/##')
echo "latest tag: ${TAG:-<无>}"
[ -z "$TAG" ] && { echo "页面里没找到 tag"; grep -oE 'Ghidra_[0-9.]+_build' /tmp/gh.html | head -3; exit 1; }

curl -sL -m 120 -x "$PROXY" -A 'Mozilla/5.0' \
  "$GH/NationalSecurityAgency/ghidra/releases/expanded_assets/$TAG" -o /tmp/assets.html
echo "assets size=$(stat -c%s /tmp/assets.html)"
ZIP=$(grep -oE 'href="[^"]*ghidra_[0-9.]+_PUBLIC_[0-9]+\.zip"' /tmp/assets.html | head -1 | sed 's/href="//;s/"$//')
echo "zip href: ${ZIP:-<无>}"
echo "$ZIP" > /tmp/ghidra_zip_path.txt
