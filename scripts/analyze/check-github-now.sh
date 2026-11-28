#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

echo "== 代理端口是否在监听（Windows 侧 $GW:7890）=="
timeout 3 bash -c "echo > /dev/tcp/$GW/7890" 2>/dev/null && echo "7890 开放" || echo "7890 不可达（代理可能关了）"

echo
echo "== 直连 github.com（不走代理）=="
curl -s -o /dev/null -m 12 -w 'HTTP %{http_code} 连接耗时 %{time_connect}s\n' https://github.com/ || echo "直连失败"

echo "== 经代理访问 github.com =="
curl -s -o /dev/null -m 20 -x "$PROXY" -w 'HTTP %{http_code}\n' https://github.com/ || echo "代理访问失败"

echo "== 经代理访问 api.github.com =="
curl -s -m 20 -x "$PROXY" -H 'Accept: application/json' -o /dev/null -w 'HTTP %{http_code}\n' https://api.github.com/ || echo "失败"

echo
echo "== 设备码是否还有效（用旧 device_code 试一次）=="
curl -s -m 20 -x "$PROXY" -H 'Accept: application/json' \
  -d 'client_id=Ov23liAuZCL4A4o5kVQT&device_code=3e31760b96a5e346ddd75e5ddb876cab479d34b7&grant_type=urn:ietf:params:oauth:grant-type:device_code' \
  https://github.com/login/oauth/access_token | head -c 300
echo
