#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"

probe() {
  printf '%-95s ' "$1"
  code=$(curl -sS -o /tmp/b.out -w '%{http_code}' --max-time 45 -x "$P" -L -A "$UA" "$1" 2>/tmp/e || true)
  echo "HTTP=$code size=$(stat -c%s /tmp/b.out 2>/dev/null) $(head -c 60 /tmp/e | tr '\n' ' ')"
}

echo "--- live wiki variants ---"
probe 'http://www.theiphonewiki.com/wiki/Firmware_Keys/9.0'
probe 'https://www.theiphonewiki.com/w/index.php?title=Firmware_Keys/9.0'
probe 'https://www.theiphonewiki.com/index.php?title=Firmware_Keys/9.0&action=raw'
probe 'https://www.theiphonewiki.com/wiki/Special:Export/Firmware_Keys/9.0'

echo
echo "--- wayback retry (site root) ---"
probe 'https://web.archive.org/web/20230101000000*/theiphonewiki.com/wiki/iPad2,1*'
probe 'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/IPad2,1_9.0*&output=json&limit=20&filter=statuscode:200'

echo
echo "--- grep.app code search ---"
probe 'https://grep.app/api/search?q=iBoot-2817.1.93'
probe 'https://grep.app/api/search?q=iPad2%2C1%209.0%20iBoot'
