#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token)
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
API="https://api.github.com/repos/CharaPTime/ios-iboot-research"

echo "== 远端文件总数 =="
curl -s -m 40 -x "$PROXY" -H "Authorization: Bearer $TOKEN" "$API/git/trees/main?recursive=1" -o /tmp/t2.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/t2.json'))
tree = [t for t in j.get('tree', []) if t['type'] == 'blob']
md = [t['path'] for t in tree if t['path'].endswith('.md')]
print('  总文件数:', len(tree))
print('  md 文件数:', len(md))
for p in sorted(md):
    print('   ', p)
PY
