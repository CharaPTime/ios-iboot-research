#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token); LOGIN=$(cat .gh_login)
GW=$(ip route | awk '/default/ {print $3; exit}'); PROXY="http://$GW:7890"
echo "== 仓库最终状态 =="
curl -s -m 30 -x "$PROXY" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/$LOGIN/ios-iboot-research" -o /tmp/rr.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/rr.json'))
print('  地址    :', j.get('html_url'))
print('  可见性  :', '公开' if not j.get('private') else '私有')
print('  默认分支:', j.get('default_branch'))
print('  大小    :', j.get('size'), 'KB')
print('  topics  :', ', '.join(j.get('topics', [])))
PY
echo
echo "== 远端文件构成 =="
curl -s -m 40 -x "$PROXY" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/$LOGIN/ios-iboot-research/git/trees/main?recursive=1" -o /tmp/tt.json
python3 - <<'PY'
import json, collections
j = json.load(open('/tmp/tt.json'))
paths = [t['path'] for t in j.get('tree', []) if t['type'] == 'blob']
print('  总文件数:', len(paths))
ext = collections.Counter(p.rsplit('.', 1)[-1] if '.' in p else '(none)' for p in paths)
for k, v in ext.most_common(8):
    print(f'    {k:8s} {v}')
md = [p for p in paths if p.endswith('.md')]
print('  md:', len(md))
for p in sorted(md):
    print('   ', p)
PY
