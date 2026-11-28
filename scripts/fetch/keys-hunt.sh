#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

echo "=== A. 试 Apple Wiki 的 MediaWiki API（带完整浏览器头）==="
for u in \
  'https://theapplewiki.com/w/api.php?action=parse&page=10B329&prop=wikitext&format=json' \
  'https://theapplewiki.com/w/api.php?action=query&list=search&srsearch=10B329&format=json'
do
  code=$(curl -sL -o /tmp/api.json -m 60 -x "$PROXY" \
    -H 'Accept: application/json,text/html;q=0.9' \
    -H 'Accept-Language: en-US,en;q=0.9' \
    -H 'User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36' \
    -w '%{http_code}' "$u")
  echo "$code $(stat -c%s /tmp/api.json) $u"
  head -c 200 /tmp/api.json; echo
done

echo
echo "=== B. 试候选页面名的 Wayback 快照 ==="
for page in \
  'theapplewiki.com/wiki/10B329_(iPad3,4)' \
  'theapplewiki.com/wiki/Firmware_Keys/10B329' \
  'theiphonewiki.com/wiki/10B329_(iPad3,4)' \
  'theiphonewiki.com/wiki/Firmware_Keys/10B329' \
  'theiphonewiki.com/wiki/Keys'
do
  snap=$(curl -s -m 45 -x "$PROXY" "http://archive.org/wayback/available?url=$page" | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin); c=d.get('archived_snapshots',{}).get('closest')
    print(c['url'] if c else '')
except Exception: print('')")
  echo "$page -> ${snap:-<none>}"
done
