#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
mkdir -p "$OUT"
PAGE="Monarch_13A344_(iPad2,1)"

echo "== CDX for $PAGE =="
curl -sS --compressed --max-time 90 -x "$P" -L -A "$UA" \
 "http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com/wiki/${PAGE}&fl=timestamp,statuscode,length&output=json&limit=10" \
 -o "$OUT/cdx-monarch.json" 2>/tmp/e || true
cat "$OUT/cdx-monarch.json"; echo

TS=$(python3 - "$OUT/cdx-monarch.json" <<'PY'
import json, sys
try:
    rows = json.load(open(sys.argv[1]))
    rows = [r for r in rows[1:] if r[1] == '200']
    print(rows[-1][0] if rows else '')
except Exception:
    print('')
PY
)
echo "snapshot: $TS"
[ -z "$TS" ] && exit 0

URL="https://web.archive.org/web/${TS}id_/https://www.theiphonewiki.com/wiki/${PAGE}"
echo "== fetch $URL =="
curl -sS --compressed --max-time 120 -x "$P" -L -A "$UA" "$URL" -o "$OUT/monarch.html" 2>/tmp/e || true
echo "size=$(stat -c%s "$OUT/monarch.html")"
python3 - "$OUT/monarch.html" <<'PY'
import re, sys
d = open(sys.argv[1], encoding='utf-8', errors='replace').read()
t = re.sub('<script.*?</script>', ' ', d, flags=re.S)
print('title:', re.search(r'<title>(.*?)</title>', t, re.S).group(1).strip() if '<title>' in t else '?')
# rows
for r in re.split(r'<tr[^>]*>', t):
    cells = [re.sub('<[^>]+>', '', c).strip() for c in re.split(r'<t[dh][^>]*>', r)]
    cells = [c for c in cells if c]
    if not cells:
        continue
    joined = ' | '.join(cells)
    if re.search(r'iBoot|LLB|iBSS|iBEC|Kernel', joined, re.I) or re.search(r'\b[0-9a-f]{32,64}\b', joined):
        print(joined[:400])
PY
