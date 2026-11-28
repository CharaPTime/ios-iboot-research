#!/bin/bash
# 1) 先强推干净历史（让 tip 不含序列号）2) 申请 delete_repo 权限用于彻底重建
set -e
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token)
LOGIN=$(cat .gh_login 2>/dev/null || echo CharaPTime)
REPO=ios-iboot-research
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

echo "== 强制推送干净历史 =="
git remote remove origin 2>/dev/null || true
git remote add origin "https://x-access-token:${TOKEN}@github.com/${LOGIN}/${REPO}.git"
git config http.proxy "$PROXY"; git config https.proxy "$PROXY"
timeout 400 git -c credential.helper= push -f -u origin main 2>&1 | tail -4

echo
echo "== 申请新的设备码（scope = repo delete_repo）=="
curl -s -m 25 -x "$PROXY" -H 'Accept: application/json' \
  -d 'client_id=Ov23liAuZCL4A4o5kVQT&scope=repo%20delete_repo' \
  https://github.com/login/device/code | tee /tmp/df.json
echo
python3 - <<'PY'
import json
j = json.load(open('/tmp/df.json'))
print()
print('设备码:', j.get('user_code'), ' 有效期', j.get('expires_in'), '秒')
open('/mnt/e/iOS/iboot-build/.device_code2', 'w').write(j.get('device_code', ''))
PY
