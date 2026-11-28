#!/bin/bash
echo "== 本机代理是否可用 =="
for p in 'http://127.0.0.1:7890' 'http://127.0.0.1:7891' 'socks5://127.0.0.1:7890'; do
  code=$(curl -s -o /dev/null -m 20 -w '%{http_code}' -x "$p" 'https://web.archive.org/' || echo ERR)
  echo "$p -> $code"
done

echo
echo "== 下载进度 =="
ls -l "$HOME/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw" 2>/dev/null
pgrep -af 'curl.*iPad3' | head -2

echo
echo "== 直连其它密钥源测试 =="
for u in 'https://api.ipsw.me/v4/device/iPad3,4' 'https://github.com' 'https://www.theiphonewiki.com/wiki/Firmware_Keys'; do
  code=$(curl -s -o /dev/null -m 25 -w '%{http_code}' "$u" || echo ERR)
  echo "$u -> $code"
done
