#!/bin/bash
export PATH="$HOME/.local/bin:$PATH"
GW=$(ip route | awk '/default/ {print $3; exit}')
echo "== 用环境变量指定 usbmuxd =="
export USBMUXD_SOCKET_ADDRESS="$GW:27015"
timeout 30 pymobiledevice3 usbmux list 2>&1 | head -25
