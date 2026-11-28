#!/bin/bash
# 通过代理从 Wayback Machine 取 theiphonewiki 的 Firmware Keys 页面
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"

get() { curl -sS --max-time 60 -x "$P" -L -A "$UA" "$1"; }

echo "== CDX: Firmware_Keys/9.0 =="
get 'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/Firmware_Keys/9.0&output=json&limit=20&filter=statuscode:200' | tee "$OUT/cdx-keys90.json" | head -c 1200; echo

echo
echo "== CDX: iPad2,1 9.0 device pages =="
get 'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/iPad2,1_9.0*&output=json&limit=40&filter=statuscode:200&collapse=urlkey' | tee "$OUT/cdx-ipad21.json" | head -c 3000; echo
