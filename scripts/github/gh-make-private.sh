#!/bin/bash
# 临时把仓库设为私有（阻断旧历史里的序列号被公开访问）
set -e
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token)
LOGIN=$(cat .gh_login 2>/dev/null || echo CharaPTime)
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
API="https://api.github.com/repos/$LOGIN/ios-iboot-research"

echo "== 设为私有 =="
code=$(curl -s -o /tmp/p.json -w '%{http_code}' -m 40 -x "$PROXY" -X PATCH \
  -H "Authorization: Bearer $TOKEN" -H 'Accept: application/vnd.github+json' \
  -d '{"private":true}' "$API")
echo "  HTTP $code"
python3 - <<'PY'
import json
try:
    j = json.load(open('/tmp/p.json'))
    print('  private =', j.get('private'), '| 地址:', j.get('html_url'))
except Exception as e:
    print('  解析失败:', e)
PY

echo
echo "== 网络连通性（给你排查用）=="
for host in github.com api.github.com; do
  t=$(curl -s -o /dev/null -m 15 -x "$PROXY" -w '%{time_total}s/%{http_code}' "https://$host/" || echo timeout)
  echo "  经代理 $host: $t"
done
