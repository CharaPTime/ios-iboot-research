#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"
q() {
  local name=$1 url=$2
  for attempt in 1 2 3; do
    curl -sS --max-time 90 -x "$P" -L -A "$UA" "$url" -o "$OUT/$name.json" 2>/tmp/e || true
    if head -c 20 "$OUT/$name.json" | grep -q '^\['; then
      echo "## $name OK ($(stat -c%s "$OUT/$name.json") bytes)"
      head -c 1200 "$OUT/$name.json"; echo
      return
    fi
    sleep 4
  done
  echo "## $name FAILED ($(head -c 80 "$OUT/$name.json" | tr -d '\n'))"
}
q ipad21_all  'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/IPad2,1&matchType=prefix&collapse=urlkey&limit=300&fl=original,timestamp&output=json'
q keys_all    'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/Firmware_Keys&matchType=prefix&collapse=urlkey&limit=300&fl=original,timestamp&output=json'
