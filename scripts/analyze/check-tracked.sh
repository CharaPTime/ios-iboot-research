#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 已跟踪文件中最大的 15 个 =="
git ls-files -z | xargs -0 du -b 2>/dev/null | sort -rn | head -15 | awk '{printf "%.1f MB\t%s\n", $1/1048576, $2}'
echo
echo "== 跟踪文件总数与总大小 =="
git ls-files | wc -l
git ls-files -z | xargs -0 du -cb 2>/dev/null | tail -1
