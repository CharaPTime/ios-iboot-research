#!/bin/bash
D="$HOME/ipsw/dec"
ART=/mnt/e/iOS/iboot-build/artifacts
echo "########## RELEASE 对象 vs LLB 9.0 镜像"
python3 /mnt/e/iOS/iboot-build/sym-match.py "$D/LLB.k93.9.0.bin" thumb \
  "$HOME/iboot/build-rel/build/ipad2-LLB-RELEASE" "$ART/LLB9.rel.csv" 0x34000000 0x38 | tail -2
awk -F, 'NR>1 && $4 != "-"' "$ART/LLB9.rel.csv" | head -10
echo
echo "########## 命中率随阈值变化（RELEASE）"
python3 - "$ART/LLB9.rel.csv" <<'PY'
import csv, sys
rows = list(csv.DictReader(open(sys.argv[1])))
for th in (0.6, 0.7, 0.8, 0.9, 1.0):
    n = sum(1 for r in rows if r['va'] != '-' and float(r['score']) >= th)
    print(f'  score >= {th}: {n} functions')
print('total source functions:', len(rows))
PY
