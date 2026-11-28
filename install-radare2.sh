#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== apt 走代理安装 radare2 =="
sudo apt-get -o Acquire::http::Proxy="$PROXY" -o Acquire::https::Proxy="$PROXY" update -qq 2>&1 | tail -3
sudo apt-get -o Acquire::http::Proxy="$PROXY" -o Acquire::https::Proxy="$PROXY" install -y -qq radare2 2>&1 | tail -5
echo
echo "== 版本 =="
r2 -v 2>/dev/null | head -3 || echo "radare2 未装上"
