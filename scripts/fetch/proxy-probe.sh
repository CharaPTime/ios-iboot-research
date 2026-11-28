#!/bin/bash
WINIP=$(ip route show default 2>/dev/null | awk '{print $3; exit}')
NS=$(grep -m1 nameserver /etc/resolv.conf 2>/dev/null | awk '{print $2}')
echo "gateway=$WINIP  resolv.conf nameserver=$NS"
for host in "$NS" "$WINIP" 127.0.0.1; do
  [ -z "$host" ] && continue
  for port in 7890; do
    printf 'proxy http://%s:%s -> ' "$host" "$port"
    code=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 -x "http://$host:$port" \
           -A 'Mozilla/5.0' https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0 2>/tmp/e || true)
    echo "HTTP=$code $(head -c 80 /tmp/e | tr '\n' ' ')"
  done
done
