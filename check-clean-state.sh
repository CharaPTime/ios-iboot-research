#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 当前跟踪文件统计 =="
echo "  总数: $(git ls-files | wc -l)"
echo "  体积: $(git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1 | cut -f1) 字节"
echo
echo "== 类型分布 =="
git ls-files | sed 's/.*\.//' | sort | uniq -c | sort -rn | head -10
echo
echo "== 是否还有 bin / html =="
echo "  bin: $(git ls-files '*.bin' | wc -l)  html: $(git ls-files '*.html' | wc -l)"
echo
echo "== 敏感串复查（工作区）=="
grep -c 'DMQL5MPZF185' ipad34-dump/ioreg_dt.txt 2>/dev/null || echo "  0（已清除）"
echo
echo "== 远端 tip 是否干净 =="
TOKEN=$(cat .gh_token); GW=$(ip route | awk '/default/ {print $3; exit}')
curl -s -m 30 -x "http://$GW:7890" -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/CharaPTime/ios-iboot-research/contents/ipad34-dump/ioreg_dt.txt" -o /tmp/f.json
python3 - <<'PY'
import json, base64
j = json.load(open('/tmp/f.json'))
c = base64.b64decode(j.get('content','')).decode('latin1', 'replace')
print('  远端文件大小:', j.get('size'))
print('  含序列号:', 'DMQL5MPZF185' in c)
PY
