#!/bin/bash
# 本地先验证修正后的检测逻辑
cd /mnt/e/iOS/iboot-build || exit 1
hits=$(git grep -nE 'IOPlatformSerialNumber"[[:space:]]*=[[:space:]]*"[A-Z0-9]{8,}"' -- '*.txt' '*.md' | grep -v 'REDACTED' || true)
if [ -n "$hits" ]; then
  echo "  ❌ 仍有序列号:"; echo "$hits"
else
  echo "  ✅ 本地检测通过（只剩 REDACTED 占位符）"
fi
echo
echo "== 提交并推送 =="
git add .github/workflows/ci.yml
git commit -q -m "ci: do not flag the REDACTED placeholder as a leaked serial" || echo "  (无变化)"
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -3
