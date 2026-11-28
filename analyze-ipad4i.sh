#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
L="$ART/ipad4i.log"
echo "== 访问最多 =="
grep -oE '(read|write) +[0-9a-f]+' "$L" | awk '{print $2}' | sort | uniq -c | sort -rn | head -12
echo
echo "== 最后 20 条（含类型）=="
grep -E 'a5-(unimp|aic|fmi|iic)' "$L" | tail -20
echo
echo "== 非 AIC 的尾部 =="
grep -E 'a5-(unimp|fmi|iic)' "$L" | tail -8
