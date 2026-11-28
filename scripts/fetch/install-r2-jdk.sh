#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
APT="-o Acquire::http::Proxy=$PROXY -o Acquire::https::Proxy=$PROXY"

echo "== 启用 universe 并安装 radare2 / openjdk =="
sudo add-apt-repository -y universe > /dev/null 2>&1 || true
sudo apt-get $APT update -qq 2>&1 | tail -2
sudo apt-get $APT install -y -qq radare2 2>&1 | tail -3
sudo apt-get $APT install -y -qq openjdk-17-jdk-headless 2>&1 | tail -3

echo
echo "== 检查 =="
r2 -v 2>/dev/null | head -2 || echo "r2: 无"
java -version 2>&1 | head -2 || echo "java: 无"
