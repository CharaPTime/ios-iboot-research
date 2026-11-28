#!/bin/bash
# 抓 iPad3,4 6.1.3 (10B329) 的固件密钥页（先直连，失败再走代理）
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki-10B329-ipad34.html
mkdir -p "$(dirname "$OUT")"
try() {
  local url="$1"
  for proxy in '' '-x http://127.0.0.1:7890'; do
    if curl -sL --max-time 60 $proxy -A 'Mozilla/5.0' "$url" -o "$OUT" && [ -s "$OUT" ]; then
      echo "OK ($proxy) $url  size=$(stat -c%s "$OUT")"
      return 0
    fi
  done
  return 1
}

for u in \
  'https://www.theiphonewiki.com/wiki/10B329_(iPad3,4)' \
  'https://www.theiphonewiki.com/wiki/IPad3,4' \
  'https://www.theiphonewiki.com/wiki/Firmware_Keys/6.x'
do
  echo "== try $u"
  if try "$u"; then break; fi
done

echo
echo "== 页面里含 iv/key/iBoot 的行 =="
grep -oiE '(iBoot|LLB|iBSS|iBEC|DeviceTree|Kernelcache)[^<]{0,120}' "$OUT" 2>/dev/null | head -20
