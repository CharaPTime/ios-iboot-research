#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 本地验证 shell 语法（CI 会做同样的事）=="
fail=0; count=0
for f in $(git ls-files '*.sh'); do
  count=$((count+1))
  if ! bash -n "$f" 2>/tmp/e; then
    fail=$((fail+1))
    echo "  ❌ $f: $(head -1 /tmp/e)"
  fi
done
echo "  检查 $count 个，失败 $fail"
