#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
F=$(ls "$ART"/awk-theapplewiki.com_wiki_Firmware_Keys_6.x.html 2>/dev/null | head -1)
echo "file: $F  size=$(stat -c%s "$F")"
python3 - "$F" <<'PY'
import re, sys, html
src = open(sys.argv[1], encoding='utf-8', errors='replace').read()
# 找 10B329 出现的位置
idxs = [m.start() for m in re.finditer('10B329', src)]
print('10B329 出现次数:', len(idxs))
if idxs:
    i = idxs[0]
    seg = src[max(0, i-300): i+6000]
    seg = re.sub(r'<[^>]+>', '|', seg)
    seg = html.unescape(seg)
    seg = re.sub(r'\|+', ' | ', seg)
    seg = re.sub(r'\s+', ' ', seg)
    print(seg[:3000])
PY
