#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
ART=/mnt/e/iOS/iboot-build/artifacts

snap_of() {
  curl -s -m 60 -x "$PROXY" "http://archive.org/wayback/available?url=$1" | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin); c=d.get('archived_snapshots',{}).get('closest')
    print(c['url'] if c else '')
except Exception: print('')"
}

for page in 'theapplewiki.com/wiki/Firmware_Keys' 'theapplewiki.com/wiki/Firmware_Keys/6.x'; do
  s=$(snap_of "$page"); echo "$page -> ${s:-<none>}"
  [ -z "$s" ] && continue
  out="$ART/awk-$(echo "$page" | tr '/' '_').html"
  code=$(curl -sL -o "$out" -m 120 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "${s/https:\/\//http:\/\/}")
  echo "   $code $(stat -c%s "$out" 2>/dev/null)"
  echo "   == 页面里的 build/keys 链接样例 =="
  grep -oE 'href="[^"]*"' "$out" | sed 's/href="//;s/"$//' | grep -E 'wiki/' | grep -viE 'Category|Special|File:|Template|Main_Page' | sed 's#.*/wiki/##' | sort -u | head -25
done
