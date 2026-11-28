#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
echo "== IPad3,4 页面里所有链接（含 10B329）=="
grep -oE 'href="[^"]*"' "$ART/wb-theiphonewiki.com_wiki_IPad3,4.html" | sed 's/href="//;s/"$//' | grep -iE '10B329|6\.1\.3|key' | head -20
echo
echo "== 页面里 6.1.3 附近文本 =="
python3 - <<'PY'
import re
html = open('/mnt/e/iOS/iboot-build/artifacts/wb-theiphonewiki.com_wiki_IPad3,4.html', encoding='utf-8', errors='replace').read()
i = html.find('6.1.3')
print(html[max(0,i-500):i+1500].replace('\n',' ')[:2000])
PY
