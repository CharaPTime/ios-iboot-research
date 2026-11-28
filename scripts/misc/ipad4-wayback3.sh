#!/bin/bash
# 用 WSL→Windows 代理（网关 IP:7890）从 Wayback 抓 iPad3,4 6.1.3 的密钥页
set -u
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"
echo "proxy = $PROXY"

fetch_avail() {
  curl -s -m 60 -x "$PROXY" "http://archive.org/wayback/available?url=$1" -o /tmp/av.json
  python3 - <<'PY'
import json
try:
    d = json.load(open('/tmp/av.json'))
    c = d.get('archived_snapshots', {}).get('closest')
    print(c['url'] if c else '')
except Exception:
    print('')
PY
}

for page in \
  'theiphonewiki.com/wiki/10B329' \
  'theiphonewiki.com/wiki/P101AP_(iPad3,4)' \
  'theiphonewiki.com/wiki/IPad3,4' \
  'theiphonewiki.com/wiki/Firmware_Keys'
do
  echo "== $page"
  snap=$(fetch_avail "$page")
  echo "   snapshot: ${snap:-<none>}"
  [ -z "$snap" ] && continue
  raw="${snap/https:\/\//http:\/\/}"
  for u in "$snap" "$raw"; do
    code=$(curl -sL -o /tmp/pg.html -m 120 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u")
    sz=$(stat -c%s /tmp/pg.html 2>/dev/null || echo 0)
    echo "   $code $sz $u"
    if [ "$code" = "200" ] && [ "$sz" -gt 5000 ]; then
      name=$(echo "$page" | tr '/()' '___')
      cp /tmp/pg.html "$ART/wb-$name.html"
      echo "   saved -> $ART/wb-$name.html"
      grep -oiE 'iBoot[^<]{0,80}' /tmp/pg.html | head -5
      break
    fi
  done
done

echo
echo "== 已保存的页面 =="
ls -l "$ART"/wb-*.html 2>/dev/null
