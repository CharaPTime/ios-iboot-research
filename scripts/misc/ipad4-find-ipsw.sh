#!/bin/bash
# 1) 查 iPad3,4 的 6.1.3 (10B329) IPSW 直链
set -e
cd /tmp
curl -s --max-time 60 'https://api.ipsw.me/v4/device/iPad3,4?type=ipsw' -o ipad34.json || {
  echo "直连失败，试代理"; curl -s --max-time 60 -x http://127.0.0.1:7890 'https://api.ipsw.me/v4/device/iPad3,4?type=ipsw' -o ipad34.json; }
python3 - <<'PY'
import json
d = json.load(open('/tmp/ipad34.json'))
print('device:', d.get('name'), d.get('identifier'))
for f in d.get('firmwares', []):
    if f.get('version') in ('6.1.3', '6.1.2', '7.0.4', '10.3.4'):
        print(f"{f['version']:8s} {f['buildid']:8s} {f['size']//1024//1024:5d} MB  {f['url']}")
PY
