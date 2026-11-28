#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
ART=/mnt/e/iOS/iboot-build/artifacts
P='Keys:BrightonMaps_10B329_(iPad3,4)'
E=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "$P")

curl -sL -m 90 -x "$PROXY" -A "$UA" \
  "https://theapplewiki.com/rest.php/v1/page/$E" -o "$ART/rest-ipad34-10B329.json"
echo "size=$(stat -c%s "$ART/rest-ipad34-10B329.json")"

python3 - "$ART/rest-ipad34-10B329.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
print('title:', d.get('title'))
src = d.get('source', '')
print('source length:', len(src))
print('---- 前 2500 字符 ----')
print(src[:2500])
PY
