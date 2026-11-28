#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
F="$ART/awk-theapplewiki.com_wiki_Firmware_Keys_6.x.html"
echo "== 含 10B329 的 Keys: 链接 =="
grep -oE 'title="Keys:[^"]*10B329[^"]*"' "$F" | sed 's/title="//;s/"$//' | sort -u
echo
echo "== 含 10B329 的 href =="
grep -oE 'href="[^"]*10B329[^"]*"' "$F" | sed 's/href="//;s/"$//' | sort -u | head -10
