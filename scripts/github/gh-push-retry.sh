#!/bin/bash
# 重试推送：给 git 配上代理
set -e
cd /mnt/e/iOS/iboot-build || exit 1
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

echo "== 配置 git 代理 =="
git config http.proxy "$PROXY"
git config https.proxy "$PROXY"
git config --local http.postBuffer 524288000
echo "  http.proxy = $(git config http.proxy)"

echo "== 推送（最多 10 分钟）=="
timeout 600 git -c credential.helper= push -u origin main 2>&1 | tail -12
echo "退出码: $?"

echo
echo "== 远端分支确认 =="
timeout 60 git -c http.proxy="$PROXY" ls-remote --heads origin 2>&1 | head -3
