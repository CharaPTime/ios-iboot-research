#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

if ! command -v sshpass > /dev/null; then
  echo "== 安装 sshpass =="
  sudo apt-get -o Acquire::http::Proxy="$PROXY" install -y -qq sshpass 2>&1 | tail -2
fi

IP=192.168.31.129
echo "== ping =="
ping -c 2 -W 2 "$IP" 2>&1 | tail -3

echo "== SSH 22 端口 =="
timeout 5 bash -c "echo > /dev/tcp/$IP/22" 2>/dev/null && echo "22 开放" || echo "22 不可达"
