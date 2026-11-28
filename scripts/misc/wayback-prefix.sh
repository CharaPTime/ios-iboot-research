#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"
q() {
  echo "### $1"
  curl -sS --max-time 90 -x "$P" -L -A "$UA" "$1" -o "$OUT/tmp.json" 2>/tmp/e || true
  echo "size=$(stat -c%s "$OUT/tmp.json" 2>/dev/null) err=$(head -c 80 /tmp/e | tr '\n' ' ')"
  head -c 1500 "$OUT/tmp.json"; echo
}
q 'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/&matchType=prefix&filter=original:.*iPad2,1_9.*&fl=original,timestamp,statuscode&collapse=urlkey&limit=30&output=json'
q 'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/Firmware_Keys/&matchType=prefix&fl=original,timestamp,statuscode&collapse=urlkey&limit=60&output=json'
