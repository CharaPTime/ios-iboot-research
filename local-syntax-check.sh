#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 本地先跑一遍语法检查（模拟 CI）=="
fail=0
ok=0
for f in $(git ls-files '*.py'); do
  if python3 -m py_compile "$f" 2>/tmp/pyerr.txt; then
    ok=$((ok+1))
  else
    fail=$((fail+1))
    echo "  ❌ $f"
    head -3 /tmp/pyerr.txt | sed 's/^/     /'
  fi
done
echo
echo "通过: $ok  失败: $fail"
# 清理 __pycache__
find . -name '__pycache__' -type d -prune -exec rm -rf {} + 2>/dev/null || true
