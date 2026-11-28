#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
URL='https://raw.githubusercontent.com/NationalSecurityAgency/ghidra/master/README.md'
for base in \
  'https://ghproxy.net/' \
  'https://gh-proxy.com/' \
  'https://mirror.ghproxy.com/' \
  'https://ghfast.top/' \
  'https://gh.llkk.cc/'
do
  code=$(curl -sL -o /tmp/gp.txt -m 25 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "${base}${URL}" || echo ERR)
  sz=$(stat -c%s /tmp/gp.txt 2>/dev/null || echo 0)
  echo "$code $sz  ${base}"
done
