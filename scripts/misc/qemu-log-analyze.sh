#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
echo "== 日志总行数: $(wc -l < "$ART/iboot-unimp.log") =="
echo "== 按前缀统计 =="
sed 's/:.*//' "$ART/iboot-unimp.log" | sort | uniq -c | sort -rn | head
echo
echo "== 最后 30 行 =="
tail -30 "$ART/iboot-unimp.log"
echo
echo "== 唯一条目（去掉数值后） =="
sed -E 's/(read|write) +([0-9a-f]+).*/\1 \2/' "$ART/iboot-unimp.log" | sort | uniq -c | sort -rn | head -20
