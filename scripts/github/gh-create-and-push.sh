#!/bin/bash
# 用已保存的 token 建仓库并推送（token 不会打印）
set -e
cd /mnt/e/iOS/iboot-build || exit 1

TOKEN=$(cat .gh_token)
LOGIN=$(cat .gh_login 2>/dev/null || echo CharaPTime)
REPO=ios-iboot-research
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"

echo "== 账号: $LOGIN =="

# 1) 建仓库（已存在则跳过）
echo "== 创建仓库 $REPO =="
code=$(curl -s -o /tmp/repo.json -w '%{http_code}' -m 30 -x "$PROXY" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Accept: application/vnd.github+json' \
  -d "{\"name\":\"$REPO\",\"description\":\"iOS iBoot research: docs, scripts, QEMU machines, real-device data\",\"private\":false,\"has_issues\":true,\"has_wiki\":false}" \
  https://api.github.com/user/repos)
echo "HTTP $code"
python3 - <<'PY'
import json
try:
    j = json.load(open('/tmp/repo.json'))
    if 'full_name' in j:
        print('  已创建:', j['full_name'], '| 默认分支:', j.get('default_branch'))
        print('  地址:', j['html_url'])
    else:
        print('  返回:', {k: j.get(k) for k in ('message','errors')})
except Exception as e:
    print('  解析失败:', e)
PY

# 2) 配置 remote（用 token 但写入 .git/config 前先确认）
git remote remove origin 2>/dev/null || true
git remote add origin "https://x-access-token:${TOKEN}@github.com/${LOGIN}/${REPO}.git"

# 3) 确保分支名为 main
git branch -M main 2>/dev/null || true

echo "== 推送 =="
git -c credential.helper= push -u origin main 2>&1 | tail -8

echo
echo "== 远端确认 =="
git remote -v | sed 's/x-access-token:[^@]*@/x-access-token:***@/'
