#!/bin/bash
F=/mnt/e/iOS/iboot-build/artifacts/aw-theapplewiki.com_wiki_P101AP.html
echo "== 含 10B329 / 6.1.3 的链接 =="
grep -oE 'href="[^"]*"' "$F" | sed 's/href="//;s/"$//' | grep -iE '10B329|6\.1\.3' | sort -u | head -20
echo
echo "== 文本里 6.1.3 附近 =="
python3 - <<'PY'
import re, html
src = open('/mnt/e/iOS/iboot-build/artifacts/aw-theapplewiki.com_wiki_P101AP.html', encoding='utf-8', errors='replace').read()
src = re.sub(r'<script.*?</script>', ' ', src, flags=re.S)
src = re.sub(r'<style.*?</style>', ' ', src, flags=re.S)
# 保留链接文字，便于看清结构
text = re.sub(r'<[^>]+>', ' ', src)
text = html.unescape(text)
text = re.sub(r'\s+', ' ', text)
i = text.find('6.1.3')
print(text[max(0,i-800):i+800] if i >= 0 else text[:800])
PY
