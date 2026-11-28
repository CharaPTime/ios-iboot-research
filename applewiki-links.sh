#!/bin/bash
F=/mnt/e/iOS/iboot-build/artifacts/aw-theapplewiki.com_wiki_P101AP.html
echo "== 全部 href（去重，前 60）=="
grep -oE 'href="[^"]*"' "$F" | sed 's/href="//;s/"$//' | sort -u | head -60
echo
echo "== 页面里出现 'Firmware' 的位置 =="
grep -oE '.{80}Firmware.{120}' "$F" | head -5
