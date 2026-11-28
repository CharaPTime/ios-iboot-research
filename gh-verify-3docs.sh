#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token)
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
curl -s -m 40 -x "$PROXY" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/CharaPTime/ios-iboot-research/git/trees/main?recursive=1" -o /tmp/t3.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/t3.json'))
tree = [t for t in j.get('tree', []) if t['type'] == 'blob']
md = sorted(t['path'] for t in tree if t['path'].endswith('.md'))
print('远端总文件数:', len(tree))
print('md 文件数:', len(md))
for p in md:
    print('  ', p)
PY
echo
echo "== docs 三个文件大小 =="
ls -lh docs/*.md | awk '{printf "  %-34s %s\n", $9, $5}'
