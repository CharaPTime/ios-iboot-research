#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build || exit 1
git config user.name "iBoot Research"
git config user.email "research@example.com"
git add -A
git commit -q -m "chore: remove sponsorship files and badges for now" || echo "  (无变化)"
timeout 300 git -c credential.helper= push origin main 2>&1 | tail -3
echo
echo "== 现在的 md =="
git ls-files '*.md' | sed 's/^/  /'
echo "== 是否还有 Sponsor 字样 =="
git grep -il 'sponsor' -- '*.md' '*.yml' || echo "  无"
