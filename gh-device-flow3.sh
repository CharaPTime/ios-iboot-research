#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== 申请同时具备 repo / workflow / delete_repo 的设备码 =="
curl -s -m 25 -x "$PROXY" -H 'Accept: application/json' \
  -d 'client_id=Ov23liAuZCL4A4o5kVQT&scope=repo%20workflow%20delete_repo' \
  https://github.com/login/device/code -o /tmp/df3.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/df3.json'))
print('  设备码:', j.get('user_code'))
print('  有效期:', j.get('expires_in'), '秒')
print('  scope :', j.get('scope', '(未返回)'))
open('/mnt/e/iOS/iboot-build/.device_code3', 'w').write(j.get('device_code', ''))
PY
