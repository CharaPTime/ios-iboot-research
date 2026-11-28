#!/bin/bash
# 通过代理拿 Wayback 快照（wiki 源站 504，但 archive.org API 可达）
PROXY=http://127.0.0.1:7890
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

echo "== availability API =="
curl -s -m 60 -x "$PROXY" 'http://archive.org/wayback/available?url=theiphonewiki.com/wiki/10B329' -o /tmp/avail.json
cat /tmp/avail.json | head -c 600
echo

SNAP=$(python3 -c "
import json
try:
    d=json.load(open('/tmp/avail.json'))
    print(d['archived_snapshots']['closest']['url'])
except Exception:
    print('')
")
echo "snapshot: $SNAP"
[ -z "$SNAP" ] && exit 1

# 试 https / http / id_ 原样
for u in "$SNAP" "${SNAP/https:\/\//http:\/\/}" "${SNAP/\/web\//\/web\/20200101000000id_\/}"; do
  code=$(curl -sL -o /tmp/wb.html -m 90 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u")
  sz=$(stat -c%s /tmp/wb.html 2>/dev/null || echo 0)
  echo "$code  $sz  $u"
  if [ "$code" = "200" ] && [ "$sz" -gt 5000 ]; then
    cp /tmp/wb.html "$ART/wiki-10B329-wayback.html"
    echo "saved -> $ART/wiki-10B329-wayback.html"
    break
  fi
done
