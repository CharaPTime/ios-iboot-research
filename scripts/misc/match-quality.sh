#!/usr/bin/env bash
ART=/mnt/e/iOS/iboot-build/artifacts
python3 - "$ART" <<'PY'
import csv, sys
art = sys.argv[1]
rows = [r for r in csv.DictReader(open(f'{art}/iBoot9.shape.csv')) if r['va'] != '-']
rows.sort(key=lambda r: -int(r['insns']))
print(f'matched {len(rows)}; 最大的 10 个匹配函数:')
for r in rows[:10]:
    print(f"  {r['symbol'][:34]:34s} insns={r['insns']:>4} shape={r['shape_score']} exact={r['exact_score']} {r['va']}")
big = [r for r in rows if int(r['insns']) >= 40]
print(f'\ninsns>=40 的匹配数: {len(big)}')
exact = [r for r in rows if float(r['exact_score']) >= 0.9]
print(f'exact>=0.9 的匹配数: {len(exact)}  (最大 insns={max((int(r["insns"]) for r in exact), default=0)})')
PY
