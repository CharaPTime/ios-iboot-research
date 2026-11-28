#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"

echo "== find snapshots of Firmware_Keys/9.x =="
curl -sS --max-time 90 -x "$P" -L -A "$UA" \
  'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/Firmware_Keys/9.x&fl=timestamp,original,statuscode&limit=20&output=json' \
  -o "$OUT/cdx-9x.json" 2>/tmp/e || true
cat "$OUT/cdx-9x.json"; echo

TS=$(python3 -c "
import json,sys
try:
    rows=json.load(open('$OUT/cdx-9x.json'))
    rows=[r for r in rows[1:] if r[2]=='200']
    print(rows[-1][0] if rows else '')
except Exception as e:
    print('')
")
echo "picked timestamp: $TS"
[ -z "$TS" ] && exit 1

URL="https://web.archive.org/web/${TS}id_/http://www.theiphonewiki.com/wiki/Firmware_Keys/9.x"
echo "== fetch $URL =="
curl -sS --max-time 120 -x "$P" -L -A "$UA" "$URL" -o "$OUT/keys-9x.html" 2>/tmp/e || true
echo "size=$(stat -c%s "$OUT/keys-9x.html" 2>/dev/null)"
head -c 400 "$OUT/keys-9x.html"; echo
echo
echo "== iPad2 mentions =="
grep -o -i -E '.{0,120}ipad2.{0,160}' "$OUT/keys-9x.html" | head -20
