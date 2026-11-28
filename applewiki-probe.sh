#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
for u in \
  'https://theapplewiki.com/wiki/10B329' \
  'https://theapplewiki.com/wiki/P101AP' \
  'https://theapplewiki.com/' \
  'https://www.theapplewiki.com/wiki/10B329'
do
  code=$(curl -sL -o /tmp/aw.html -m 60 -x "$PROXY" -A 'Mozilla/5.0' -w '%{http_code}' "$u" || echo ERR)
  sz=$(stat -c%s /tmp/aw.html 2>/dev/null || echo 0)
  echo "$code  $sz  $u"
  if [ "$code" = "200" ] && [ "$sz" -gt 3000 ]; then
    cp /tmp/aw.html "/mnt/e/iOS/iboot-build/artifacts/applewiki-$(echo "$u" | md5sum | cut -c1-8).html"
  fi
done
