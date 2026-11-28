#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

echo "== CDX: theapplewiki.com 里含 10B329 的 URL =="
curl -s -m 90 -x "$PROXY" 'http://web.archive.org/cdx/search/cdx?url=theapplewiki.com&matchType=domain&output=json&filter=original:.*10B329.*&collapse=urlkey&limit=60' -o /tmp/cdx1.json
head -c 400 /tmp/cdx1.json; echo
python3 - <<'PY'
import json
try:
    rows = json.load(open('/tmp/cdx1.json'))
    for r in rows[1:]:
        print(r[1], r[2])
except Exception as e:
    print('parse fail:', e)
PY

echo
echo "== CDX: theiphonewiki.com 里含 10B329 的 URL =="
curl -s -m 90 -x "$PROXY" 'http://web.archive.org/cdx/search/cdx?url=theiphonewiki.com&matchType=domain&output=json&filter=original:.*10B329.*&collapse=urlkey&limit=60' -o /tmp/cdx2.json
python3 - <<'PY'
import json
try:
    rows = json.load(open('/tmp/cdx2.json'))
    for r in rows[1:]:
        print(r[1], r[2])
except Exception as e:
    print('parse fail:', e)
PY
