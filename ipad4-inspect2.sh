#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
F="$ART/wb-theiphonewiki.com_wiki_IPad3,4.html"
echo "== 所有 wiki 链接 =="
grep -oE 'href="[^"]*"' "$F" | sed 's/href="//;s/"$//' | grep -E 'theiphonewiki|/wiki/' | sed 's#.*/wiki/##' | sort -u | head -40
echo
echo "== 固件表附近文本（去标签）=="
python3 - <<'PY'
import re, html
src = open('/mnt/e/iOS/iboot-build/artifacts/wb-theiphonewiki.com_wiki_IPad3,4.html', encoding='utf-8', errors='replace').read()
# 去掉脚本/样式
src = re.sub(r'<script.*?</script>', ' ', src, flags=re.S)
src = re.sub(r'<style.*?</style>', ' ', src, flags=re.S)
text = re.sub(r'<[^>]+>', ' ', src)
text = html.unescape(text)
text = re.sub(r'\s+', ' ', text)
i = text.find('Firmware')
print(text[i:i+1200] if i >= 0 else text[:1200])
PY
