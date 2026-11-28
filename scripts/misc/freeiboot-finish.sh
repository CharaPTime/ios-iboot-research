#!/bin/bash
set -e
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== 安装 libpng/openssl/zlib 开发包 =="
sudo apt-get -o Acquire::http::Proxy="$PROXY" -o Acquire::https::Proxy="$PROXY" install -y -qq libpng-dev libssl-dev zlib1g-dev 2>&1 | tail -3
echo
cd "$HOME/FreeiBoot-master"
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -8
echo "---- 产物 ----"
ls -l *.bin *.img3 ipad_1g_openiboot 2>/dev/null
