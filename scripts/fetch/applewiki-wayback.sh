#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

for page in 'theapplewiki.com/wiki/10B329' 'theapplewiki.com/wiki/P101AP'; do
  echo "== $page"
  curl -s -m 60 -x "$PROXY" "http://archive.org/wayback/available?url=$page" -o /tmp/av.json
  snap=$(python3 -c "
import json
try:
    d=json.load(open('/tmp/av.json')); c=d.get('archived_snapshots',{}).get('closest')
    print(c['url'] if c else '')
except Exception: print('')")
  echo "   snapshot: ${snap:-<none>}"
  [ -z "$snap" ] && continue
  raw="${snap/https:\/\//http:\/\/}"
  for u in "$raw" "$snap"; do
    code=$(curl -sL -o /tmp/p.html -m 120 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u")
    sz=$(stat -c%s /tmp/p.html 2>/dev/null || echo 0)
    echo "   $code $sz $u"
    if [ "$code" = "200" ] && [ "$sz" -gt 4000 ]; then
      out="$ART/aw-$(echo "$page" | tr '/()' '___').html"
      cp /tmp/p.html "$out"
      echo "   saved -> $out"
      break
    fi
  done
done
ls -l "$ART"/aw-*.html 2>/dev/null
