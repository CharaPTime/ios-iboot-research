#!/bin/bash
for u in https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0 \
         https://theiphonewiki.com/wiki/Firmware_Keys/9.0 \
         https://web.archive.org/ \
         https://api.github.com/ \
         https://ipsw.me/api/; do
  printf '%-58s ' "$u"
  code=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 25 -L -A 'Mozilla/5.0' "$u" 2>/tmp/curlerr || true)
  echo "HTTP=$code $(head -c 100 /tmp/curlerr | tr '\n' ' ')"
done
