#!/bin/bash
# 维基可能是间歇性 504，重试几次
for i in 1 2 3 4; do
  for u in 'https://www.theiphonewiki.com/wiki/10B329' 'http://www.theiphonewiki.com/wiki/10B329'; do
    code=$(curl -sL -o /tmp/w.html -m 40 -w '%{http_code}' -A 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' "$u" || echo ERR)
    sz=$(stat -c%s /tmp/w.html 2>/dev/null || echo 0)
    echo "attempt $i  $code  $sz  $u"
    if [ "$code" = "200" ] && [ "$sz" -gt 5000 ]; then
      cp /tmp/w.html /mnt/e/iOS/iboot-build/artifacts/wiki-10B329.html
      echo "保存成功"; exit 0
    fi
  done
  sleep 8
done
echo "仍然不可达"
