#!/bin/bash
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki-10B329-ipad34.html
echo "== 当前页面内容 =="
cat "$OUT" | head -20
echo
echo "== 试 10B329 主页面 =="
for u in 'https://www.theiphonewiki.com/wiki/10B329' 'https://www.theiphonewiki.com/wiki/Firmware_Keys'; do
  code=$(curl -sL --max-time 60 -A 'Mozilla/5.0' -w '%{http_code}' "$u" -o /tmp/k.html)
  echo "$u -> HTTP $code size=$(stat -c%s /tmp/k.html)"
  grep -oiE 'iPad3,4|10B329|iBoot' /tmp/k.html | sort | uniq -c | head -5
done
