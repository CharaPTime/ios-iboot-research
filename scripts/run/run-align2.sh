#!/bin/bash
cd "$HOME/iboot" || exit 1
B="$PWD/build-iboot-rel"
ART=/mnt/e/iOS/iboot-build/artifacts
IMG="$HOME/ipsw/dec/iBoot.k93.9.0.bin"

echo "== 1) 用字符串集合 Jaccard 生成源码函数级锚点 =="
python3 /mnt/e/iOS/iboot-build/anchors3.py "$B/build/ipad2-iBoot-RELEASE" "$IMG" 0x9FF00000 \
        "$ART/iBoot9.anchors.jaccard.csv" | tail -2

echo
echo "== 2) 合并两批锚点（符号表里的 235 个 + Jaccard 的 45 个） =="
python3 - "$ART" <<'PY'
import csv, sys
art = sys.argv[1]
best = {}
for r in csv.DictReader(open(f'{art}/iBoot9.0.symbols.csv')):
    if r['va'] != '-':
        best[r['name']] = r['va']
for r in csv.DictReader(open(f'{art}/iBoot9.anchors.jaccard.csv')):
    best.setdefault(r['function'], r['func_va'])
with open(f'{art}/anchors.combined.csv', 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['va', 'name'])
    for n, v in best.items():
        w.writerow([v, n])
print(f'combined anchors: {len(best)}')
PY

echo
echo "== 3) 跑锚点约束对齐 =="
grep -E '^/' "$B/link_order.txt" > "$B/link_order.clean"
python3 /mnt/e/iOS/iboot-build/align-order.py "$IMG" 0x9FF00000 \
  "$B/build/ipad2-iBoot-RELEASE" "$B/link_order.clean" \
  "$ART/anchors.combined.csv" "$ART/iBoot9.aligned.csv"
