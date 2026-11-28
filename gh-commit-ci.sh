#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
git config user.name "iBoot Research"
git config user.email "research@example.com"
git add -A
git commit -q -m "ci: add GitHub Actions (python/shell syntax + docs sanity) and .gitattributes" || echo "  (无变化)"
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -3

echo
echo "== 触发后查看 workflow 状态 =="
TOKEN=$(cat .gh_token); GW=$(ip route | awk '/default/ {print $3; exit}')
sleep 8
curl -s -m 40 -x "http://$GW:7890" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/CharaPTime/ios-iboot-research/actions/runs?per_page=3" -o /tmp/runs.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/runs.json'))
runs = j.get('workflow_runs', [])
print('  runs:', len(runs))
for r in runs[:3]:
    print(f"  #{r['run_number']} {r['name']} status={r['status']} conclusion={r['conclusion']}")
PY
