#!/bin/bash
python3 /mnt/e/iOS/iboot-build/reclass-docs.py
echo
echo "== docs/ 结果 =="
for f in /mnt/e/iOS/iboot-build/docs/*.md; do
  printf "  %-42s %6s KB  %5s 行\n" "$(basename $f)" $(( $(stat -c%s "$f") / 1024 )) "$(wc -l < "$f")"
done
