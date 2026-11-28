#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
ART=/mnt/e/iOS/iboot-build/artifacts
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'

get() {
  curl -sL -o "$2" -m 90 -x "$PROXY" -A "$UA" \
    -H 'Accept: text/html,application/xhtml+xml' -H 'Accept-Language: en-US,en;q=0.9' \
    -w '%{http_code}' "$1"
}

echo "== 首页 =="
code=$(get 'https://theapplewiki.com/' /tmp/home.html); echo "$code $(stat -c%s /tmp/home.html)"
echo "== iPad (4th generation) 页 =="
code=$(get 'https://theapplewiki.com/wiki/IPad_(4th_generation)' "$ART/aw-ipad4.html"); echo "$code $(stat -c%s "$ART/aw-ipad4.html")"
echo
echo "== 该页里与 firmware keys 相关的链接 =="
grep -oE 'href="[^"]*"' "$ART/aw-ipad4.html" 2>/dev/null | sed 's/href="//;s/"$//' | grep -iE 'key|firmware|10B329' | sort -u | head -20
