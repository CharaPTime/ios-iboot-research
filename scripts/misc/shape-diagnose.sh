#!/usr/bin/env bash
# shape 结果诊断：分数分布 / 与 k-gram 的重合度
ART=/mnt/e/iOS/iboot-build/artifacts
python3 - "$ART" <<'PY'
import csv, sys, collections
art = sys.argv[1]
shape = list(csv.DictReader(open(f'{art}/LLB9.shape.csv')))
kgram = {r['va'] for r in csv.DictReader(open(f'{art}/LLB9.rel.csv')) if r['va'] != '-'}
sh = [r for r in shape if r['va'] != '-']
print(f'shape matched: {len(sh)} / {len(shape)}')
print(f'  其中与 k-gram 同一地址: {sum(1 for r in sh if r["va"] in kgram)}')
print(f'  shape 新增: {sum(1 for r in sh if r["va"] not in kgram)}')
b = collections.Counter()
for r in shape:
    b[round(float(r['shape_score'] or 0), 1)] += 1
print('shape_score 分布（取每函数最佳）:')
for k in sorted(b):
    print(f'   {k:.1f}: {b[k]:3d}  {"#" * min(b[k] // 4, 60)}')
ex = [float(r['exact_score'] or 0) for r in shape]
print(f'  exact_score >= 0.9 的函数数: {sum(1 for x in ex if x >= 0.9)}')
PY
