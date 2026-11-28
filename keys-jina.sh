#!/bin/bash
# 用文本代理服务绕过 CloudFront 504
try() {
  local url="$1" out="$2"
  code=$(curl -sL -o "$out" -m 90 -w '%{http_code}' -A 'Mozilla/5.0' "$url" || echo ERR)
  echo "$code  $(stat -c%s "$out" 2>/dev/null || echo 0)  $url"
}
try 'https://r.jina.ai/https://www.theiphonewiki.com/wiki/10B329' /tmp/j1.txt
try 'https://r.jina.ai/https://www.theiphonewiki.com/wiki/Firmware_Keys' /tmp/j2.txt
echo
echo "== j1 内容片段 =="
head -c 600 /tmp/j1.txt 2>/dev/null
echo
echo "== 是否含 iPad3,4 =="
grep -c 'iPad3,4' /tmp/j1.txt 2>/dev/null || true
