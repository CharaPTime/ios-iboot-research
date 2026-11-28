#!/bin/bash
# 重建干净历史并重新上传（清除已泄露的序列号 + 去掉 Apple 衍生产物与网页快照）
set -e
cd /mnt/e/iOS/iboot-build || exit 1

TOKEN=$(cat .gh_token)
LOGIN=$(cat .gh_login 2>/dev/null || echo CharaPTime)
REPO=ios-iboot-research
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
API="https://api.github.com/repos/$LOGIN/$REPO"

echo "== 1) .gitignore 补充 =="
python3 - <<'PY'
p = '/mnt/e/iOS/iboot-build/.gitignore'
s = open(p).read()
add = '''
# Apple 固件的衍生产物（可脚本再生，法律上不宜公开）
artifacts/*.bin
# 第三方网页快照（版权）
artifacts/*.html
# 脱敏前的原始导出
ipad34-dump/*.orig
'''
if 'artifacts/*.bin' not in s:
    open(p, 'w').write(s + add)
    print('  已补充规则')
else:
    print('  已有规则')
PY

echo "== 2) 删除远端仓库（清空历史）=="
code=$(curl -s -o /dev/null -w '%{http_code}' -m 30 -x "$PROXY" -X DELETE \
  -H "Authorization: Bearer $TOKEN" "$API")
echo "  DELETE -> HTTP $code"

echo "== 3) 重建本地 git 历史 =="
rm -rf .git
git init -q
git config user.name "iBoot Research"
git config user.email "research@example.com"
git branch -M main
git add -A
git commit -q -m "iOS iBoot research: 3 thematic docs, scripts, QEMU machines, real-device data (sanitized)"
echo "  文件数: $(git ls-files | wc -l)"
echo "  体积: $(git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1 | cut -f1) 字节"

echo "== 4) 重新创建仓库 =="
code=$(curl -s -o /tmp/r2.json -w '%{http_code}' -m 30 -x "$PROXY" \
  -H "Authorization: Bearer $TOKEN" -H 'Accept: application/vnd.github+json' \
  -d "{\"name\":\"$REPO\",\"description\":\"iOS iBoot research: docs, QEMU machines, real-device data\",\"private\":false}" \
  https://api.github.com/user/repos)
echo "  POST -> HTTP $code"

echo "== 5) 推送 =="
git remote add origin "https://x-access-token:${TOKEN}@github.com/${LOGIN}/${REPO}.git"
git config http.proxy "$PROXY"
git config https.proxy "$PROXY"
timeout 400 git -c credential.helper= push -u origin main 2>&1 | tail -4

echo "== 6) 设置 topics =="
curl -s -o /dev/null -w '  topics HTTP %{http_code}\n' -m 30 -x "$PROXY" -X PUT \
  -H "Authorization: Bearer $TOKEN" -H 'Accept: application/vnd.github+json' \
  -d '{"names":["ios","iboot","reverse-engineering","qemu","arm","firmware","apple"]}' \
  "https://api.github.com/repos/$LOGIN/$REPO/topics"
