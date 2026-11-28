#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "proxy = $PROXY"
for u in \
  'https://github.com/NationalSecurityAgency/ghidra/releases' \
  'https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest' \
  'https://download.oracle.com/' \
  'http://archive.ubuntu.com/ubuntu/' \
  'https://pypi.org/simple/' \
  'https://sourceforge.net/'
do
  code=$(curl -sL -o /dev/null -m 30 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u" || echo ERR)
  echo "$code  $u"
done
echo
echo "== 已安装的 JDK? =="
command -v java || echo "(无 java)"
