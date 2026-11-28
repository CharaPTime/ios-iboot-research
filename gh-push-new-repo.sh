#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
TOKEN=$(cat .gh_token)
LOGIN=$(cat .gh_login)
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
REPO=ios-iboot-research

echo "== 推送（含 .github/workflows/ci.yml）=="
git remote remove origin 2>/dev/null || true
git remote add origin "https://x-access-token:${TOKEN}@github.com/${LOGIN}/${REPO}.git"
git config http.proxy "$PROXY"; git config https.proxy "$PROXY"
timeout 400 git -c credential.helper= push -u origin main 2>&1 | tail -4

echo
echo "== 设置 topics =="
curl -s -o /dev/null -w '  HTTP %{http_code}\n' -m 30 -x "$PROXY" -X PUT \
  -H "Authorization: Bearer $TOKEN" -H 'Accept: application/vnd.github+json' \
  -d '{"names":["ios","iboot","reverse-engineering","qemu","arm","firmware","apple"]}' \
  "https://api.github.com/repos/$LOGIN/$REPO/topics"

echo
echo "== 等待 CI 启动（20 秒）=="
sleep 20
curl -s -m 40 -x "$PROXY" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/$LOGIN/$REPO/actions/runs?per_page=5" -o /tmp/runs2.json
python3 - <<'PY'
import json
j = json.load(open('/tmp/runs2.json'))
runs = j.get('workflow_runs', [])
print('  runs:', len(runs))
for r in runs[:5]:
    print(f"  #{r['run_number']} {r['name']:<16} status={r['status']:<10} conclusion={r['conclusion']}")
PY
