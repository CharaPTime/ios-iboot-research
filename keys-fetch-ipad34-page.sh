#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
ART=/mnt/e/iOS/iboot-build/artifacts
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
PAGE='Keys:BrightonMaps_10B329_(iPad3,4)'
URL="https://theapplewiki.com/wiki/$PAGE"
OUT="$ART/keys-BrightonMaps-10B329-iPad3,4.html"

echo "== 先直连 =="
code=$(curl -sL -o /tmp/k1.html -m 90 -x "$PROXY" -A "$UA" \
  -H 'Accept: text/html,application/xhtml+xml' -H 'Accept-Language: en-US,en;q=0.9' \
  -w '%{http_code}' "$URL")
echo "direct -> $code $(stat -c%s /tmp/k1.html)"

if [ "$code" != "200" ]; then
  echo "== 试 Wayback =="
  snap=$(curl -s -m 60 -x "$PROXY" "http://archive.org/wayback/available?url=theapplewiki.com/wiki/$PAGE" | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin); c=d.get('archived_snapshots',{}).get('closest')
    print(c['url'] if c else '')
except Exception: print('')")
  echo "snapshot: ${snap:-<none>}"
  if [ -n "$snap" ]; then
    code=$(curl -sL -o /tmp/k1.html -m 120 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "${snap/https:\/\//http:\/\/}")
    echo "wayback -> $code $(stat -c%s /tmp/k1.html)"
  fi
fi

if [ "$code" = "200" ] && [ "$(stat -c%s /tmp/k1.html)" -gt 3000 ]; then
  cp /tmp/k1.html "$OUT"
  echo "saved -> $OUT"
fi
