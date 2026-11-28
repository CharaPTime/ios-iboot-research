#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== misc 组里的脚本（看名字找规律）=="
ls scripts/misc/ | sed 's/\.sh$//' | head -60
echo "  ... 共 $(ls scripts/misc/ | wc -l) 个"
echo
echo "== 有哪些前缀（前 3 段）=="
ls scripts/misc/ | sed 's/\.sh$//' | cut -d- -f1 | sort | uniq -c | sort -rn | head -20
echo
echo "== .py 之间互相 import =="
grep -l 'import dtparse\|from dtparse' *.py 2>/dev/null
