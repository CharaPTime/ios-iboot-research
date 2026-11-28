#!/bin/bash
echo "== WSL 环境变量里的代理 =="
env | grep -i -E 'proxy' || echo "(无)"
echo
GW=$(ip route | awk '/default/ {print $3; exit}')
echo "默认网关: $GW"
echo "resolv.conf nameserver: $(grep nameserver /etc/resolv.conf | head -1)"
for p in "$GW:7890" "$GW:7891" "$GW:10809" "$GW:1080"; do
  code=$(curl -s -o /dev/null -m 8 -w '%{http_code}' -x "http://$p" 'https://api.ipsw.me/v4/device/iPad3,4' || echo ERR)
  echo "proxy $p -> $code"
done
