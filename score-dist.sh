#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
python3 - "$ART/LLB9.rel.csv" <<'PY'
import csv, sys
rows = list(csv.DictReader(open(sys.argv[1])))
hits = [r for r in rows if r['va'] != '-']
print('matched:', len(hits), 'of', len(rows))
# 分数分布（未命中的最高分）
import collections
buckets = collections.Counter()
for r in rows:
    s = float(r['score'] or 0)
    buckets[round(s, 1)] += 1
for k in sorted(buckets):
    print(f'  best-score {k:.1f}: {buckets[k]} functions')
print()
for name in ('main_llb', 'platform_init', 'platform_early_init', 'find_boot_images',
             'mount_bootfs', 'platform_quiesce_hardware', 'target_init', 'boot_iboot',
             'image3_load', 'do_common_autoboot', 'main_task', 'prepare_and_jump'):
    for r in rows:
        if r['symbol'] == name:
            print(f'  {name:28s} insns={r["insns"]:>4}  score={r["score"]}  va={r["va"]}')
PY
