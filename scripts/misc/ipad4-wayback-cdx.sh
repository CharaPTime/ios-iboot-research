#!/bin/bash
# 维基被 CloudFront 挡了（504），改用 Wayback 快照找 10B329 的密钥表
set -u
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

fetch() {  # url outfile
  for proxy in '' '-x http://127.0.0.1:7890'; do
    if curl -sL --max-time 120 $proxy -A 'Mozilla/5.0' "$1" -o "$2" && [ -s "$2" ]; then
      return 0
    fi
  done
  return 1
}

echo "== CDX 查询 =="
for pat in 'theiphonewiki.com/wiki/10B329*' 'theiphonewiki.com/wiki/Firmware_Keys*'; do
  echo "--- $pat"
  fetch "http://web.archive.org/cdx/search/cdx?url=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "$pat")&output=json&limit=30&filter=statuscode:200" /tmp/cdx.json && \
    python3 - <<'PY'
import json
try:
    rows = json.load(open('/tmp/cdx.json'))
except Exception as e:
    print('  (CDX 解析失败)', e); raise SystemExit
for r in rows[1:]:
    print('  ', r[1], r[2])
PY
done
