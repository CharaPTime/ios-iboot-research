#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== 直连 github.com =="
curl -s -o /dev/null -m 15 -w '%{http_code}\n' https://github.com/login/device/code || echo ERR
echo "== 经代理 =="
curl -s -o /dev/null -m 20 -x "$PROXY" -w '%{http_code}\n' https://github.com/login/device/code || echo ERR
echo "== 经代理 POST 设备码（用你的 Client ID）=="
curl -s -m 25 -x "$PROXY" \
  -H "Accept: application/json" \
  -d "client_id=Ov23liAuZCL4A4o5kVQT&scope=repo" \
  https://github.com/login/device/code | head -c 500
echo
