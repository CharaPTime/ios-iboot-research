#!/bin/bash
set -u
echo "== 连通性测试 =="
for u in 'https://web.archive.org/' 'http://archive.org/wayback/available?url=theiphonewiki.com/wiki/10B329' 'https://raw.githubusercontent.com/'; do
  code=$(curl -s -o /dev/null -m 30 -w '%{http_code}' "$u" || echo ERR)
  echo "$u -> $code"
done

echo
echo "== 试 wayback available API =="
curl -s -m 60 'http://archive.org/wayback/available?url=theiphonewiki.com/wiki/10B329' | head -c 500
echo
echo "== 试直接抓快照 =="
curl -sL -m 90 'https://web.archive.org/web/2021id_/https://www.theiphonewiki.com/wiki/10B329' -o /tmp/wb.html
echo "size=$(stat -c%s /tmp/wb.html 2>/dev/null)"
grep -oiE 'iPad3,4|iBoot|10B329' /tmp/wb.html 2>/dev/null | sort | uniq -c | head
