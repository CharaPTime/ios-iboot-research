#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== 探测 JDK 21 下载源 =="
for u in \
  'https://download.oracle.com/java/21/latest/jdk-21_linux-x64_bin.tar.gz' \
  'https://api.adoptium.net/v3/binary/latest/21/ga/linux/x64/jdk/hotspot/normal/eclipse' \
  'https://download.java.net/java/GA/jdk21/latest/GPL/openjdk-21_linux-x64_bin.tar.gz'
do
  code=$(curl -sIL -o /dev/null -m 40 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u" || echo ERR)
  echo "$code  $u"
done
