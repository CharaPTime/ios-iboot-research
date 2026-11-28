#!/bin/bash
set -e
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
if ! command -v scons > /dev/null; then
  echo "== 安装 scons =="
  pip3 install --proxy "$PROXY" -q scons 2>&1 | tail -3 || sudo apt-get -o Acquire::http::Proxy="$PROXY" install -y -qq scons 2>&1 | tail -3
fi
command -v scons && scons --version | head -3 || echo "scons 装不上"
echo
echo "== 交叉编译器 =="
arm-none-eabi-gcc --version | head -2
