#!/bin/bash
P="http://172.19.224.1:7890"
probe() {
  printf '%-72s ' "$1"
  code=$(curl -sS -o /tmp/body.out -w '%{http_code}' --max-time 40 -x "$P" -L -A 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' "$1" 2>/tmp/e || true)
  echo "HTTP=$code size=$(stat -c%s /tmp/body.out 2>/dev/null) $(head -c 70 /tmp/e | tr '\n' ' ')"
}
probe https://web.archive.org/
probe 'https://web.archive.org/web/2020/https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0'
probe 'https://www.theiphonewiki.com/w/api.php?action=parse&page=Firmware_Keys/9.0&format=json'
probe https://api.github.com/
probe 'https://api.github.com/search/repositories?q=firmware+keys+ios&per_page=5'
