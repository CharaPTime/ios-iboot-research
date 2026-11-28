#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 本地跟踪的 md =="
git ls-files '*.md' | sed 's/^/  /'
echo
echo "== 远端（HEAD）的 md =="
TOKEN=$(cat .gh_token); GW=$(ip route | awk '/default/ {print $3; exit}')
curl -s -m 40 -x "http://$GW:7890" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/CharaPTime/ios-iboot-research/git/trees/main?recursive=1" -o /tmp/t4.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/t4.json'))
tree = [t for t in j.get('tree', []) if t['type'] == 'blob']
md = sorted(t['path'] for t in tree if t['path'].endswith('.md'))
print('  文件总数:', len(tree))
print('  md:', len(md))
for p in md:
    print('   ', p)
PY
