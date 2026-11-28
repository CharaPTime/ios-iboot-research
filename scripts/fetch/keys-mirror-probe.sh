#!/bin/bash
# 维基被墙/504，试镜像站与其它可达的密钥源
for u in \
  'https://iphonedev.wiki/10B329' \
  'https://iphonedev.wiki/index.php?title=10B329' \
  'https://www.iphonedev.wiki/10B329' \
  'https://ioswiki.dev/10B329' \
  'https://firmwarekeys.com/' \
  'https://api.github.com/repos/blacktop/ipsw' \
  'https://cdn.jsdelivr.net/gh/'
do
  code=$(curl -sL -o /tmp/probe.out -m 25 -w '%{http_code}' -A 'Mozilla/5.0' "$u" || echo ERR)
  sz=$(stat -c%s /tmp/probe.out 2>/dev/null || echo 0)
  echo "$code  $sz  $u"
done
