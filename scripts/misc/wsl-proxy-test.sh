#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
echo "GW=$GW"
code=$(curl -s -o /dev/null -m 20 -w '%{http_code}' -x "http://$GW:7890" 'https://api.ipsw.me/v4/device/iPad3,4' || echo ERR)
echo "via $GW:7890 -> $code"
