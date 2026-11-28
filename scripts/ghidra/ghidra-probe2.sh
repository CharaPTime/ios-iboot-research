#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== /tmp/gh.html 的标题 =="
grep -oE '<title>[^<]*</title>' /tmp/gh.html | head -2
echo
echo "== 试 api.github.com 经 gh-proxy =="
for u in \
  'https://gh-proxy.com/https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest' \
  'https://gh-proxy.com/https://github.com/NationalSecurityAgency/ghidra/releases/latest' \
  'https://gh-proxy.com/https://github.com/NationalSecurityAgency/ghidra/releases'
do
  code=$(curl -sL -o /tmp/t2.html -m 60 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u" || echo ERR)
  echo "$code $(stat -c%s /tmp/t2.html) $u"
  grep -oE 'Ghidra_[0-9.]+_build' /tmp/t2.html | head -2
done
