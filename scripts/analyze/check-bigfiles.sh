#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== artifacts 里大于 500KB 的文件 =="
find artifacts -maxdepth 1 -type f -size +500k -printf '%s\t%p\n' 2>/dev/null | sort -rn | head -15 | awk '{printf "%.1f MB\t%s\n", $1/1048576, $2}'
echo
echo "== ipad34-dump =="
ls -lh ipad34-dump/ 2>/dev/null | tail -5
