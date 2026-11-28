#!/bin/bash
# 启动 iPad 4 (iPad3,4) iOS 6.1.3 IPSW 下载（后台，可断点续传）
mkdir -p "$HOME/ipsw"
cd "$HOME/ipsw" || exit 1
URL='https://secure-appldnld.apple.com/iOS6.1/091-2407.20130319.vs6yt/iPad3,4_6.1.3_10B329_Restore.ipsw'
OUT='iPad3,4_6.1.3_10B329_Restore.ipsw'
if pgrep -f "curl.*$OUT" > /dev/null; then
  echo "已经在下载中"
else
  nohup curl -L --retry 3 -C - --max-time 7200 -o "$OUT" "$URL" > dl-ipad4.log 2>&1 &
  echo "已启动下载 pid=$!"
fi
sleep 15
ls -l "$OUT" 2>/dev/null || echo "(文件还没出现)"
tail -2 dl-ipad4.log 2>/dev/null
