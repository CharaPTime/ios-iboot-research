#!/bin/bash
# 验证仓库内容，并设置 topics
set -e
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token)
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
API="https://api.github.com/repos/CharaPTime/ios-iboot-research"

curl -s -m 30 -x "$PROXY" -H "Authorization: Bearer $TOKEN" "$API" -o /tmp/r.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/r.json'))
print('== 仓库信息 ==')
for k in ('full_name','html_url','description','default_branch','size','private'):
    print(f'  {k}: {j.get(k)}')
PY

echo
echo "== 顶层文件（前 15 个）=="
curl -s -m 30 -x "$PROXY" -H "Authorization: Bearer $TOKEN" "$API/contents/" -o /tmp/c.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/c.json'))
print('  条目数:', len(j))
for it in j[:15]:
    print(f"  {it['type'][:3]:4s} {it['name']}")
PY

echo
echo "== 仓库文件总数（递归树）=="
curl -s -m 40 -x "$PROXY" -H "Authorization: Bearer $TOKEN" \
  "$API/git/trees/main?recursive=1" -o /tmp/t.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/t.json'))
tree = j.get('tree', [])
blobs = [t for t in tree if t['type'] == 'blob']
print('  文件数:', len(blobs), '| 截断:', j.get('truncated'))
print('  示例:', ', '.join(t['path'] for t in blobs[:5]))
PY

echo
echo "== 设置 topics =="
code=$(curl -s -o /tmp/topics.json -w '%{http_code}' -m 30 -x "$PROXY" -X PUT \
  -H "Authorization: Bearer $TOKEN" -H 'Accept: application/vnd.github+json' \
  -d '{"names":["ios","iboot","reverse-engineering","qemu","arm","firmware","apple"]}' \
  "$API/topics")
echo "  HTTP $code -> $(python3 -c "import json;print(json.load(open('/tmp/topics.json')).get('names'))" 2>/dev/null)"
