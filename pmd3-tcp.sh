#!/bin/bash
export PATH="$HOME/.local/bin:$PATH"
GW=$(ip route | awk '/default/ {print $3; exit}')
echo "尝试连接 Windows 上的 usbmuxd: $GW:27015"
timeout 30 pymobiledevice3 usbmux --usbmux "$GW:27015" list 2>&1 | head -20
