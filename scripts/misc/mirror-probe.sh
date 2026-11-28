#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"
try() {
  printf '%-90s ' "$1"
  code=$(curl -sS -o "$OUT/last.html" -w '%{http_code}' --max-time 60 -x "$P" -L -A "$UA" "$1" 2>/tmp/e || true)
  sz=$(stat -c%s "$OUT/last.html" 2>/dev/null)
  echo "HTTP=$code size=$sz $(head -c 60 /tmp/e | tr '\n' ' ')"
  if [ "${code}" = "200" ] && [ "$sz" -gt 2000 ]; then
    cp "$OUT/last.html" "$OUT/$(echo "$1" | md5sum | cut -c1-8).html"
  fi
}
try 'https://r.jina.ai/https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0'
try 'https://archive.ph/newest/https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0'
try 'https://archive.ph/https://www.theiphonewiki.com/wiki/'
try 'https://r.jina.ai/https://www.theiphonewiki.com/wiki/IPad2,1_9.0_(13A344)'
ls -l "$OUT" | tail -8
