#!/usr/bin/env python3
"""
merge-9.0: 把 k-gram 精确匹配与字符串锚点合并成一张符号表，并估算覆盖率。

  merged CSV: va, name, source_object, method, evidence
  ghidra txt: 地址 名字
同时统计镜像里能识别出的函数序言数量，给出覆盖率。
"""
import csv, os, re, sys

ART = '/mnt/e/iOS/iboot-build/artifacts'
TEXT_BASE = {'LLB': 0x34000000, 'iBoot': 0x9FF00000}


def sanitize(s):
    s = re.sub(r'[^0-9A-Za-z_]+', '_', s).strip('_')
    return s[:40] or 'str'


def count_prologues(path):
    blob = open(path, 'rb').read()
    n = 0
    for i in range(0, len(blob) - 4, 2):
        w = blob[i:i + 4]
        if w[1] == 0xb5:                       # thumb 16-bit push
            n += 1
        elif i % 4 == 0 and w[2] == 0x2d and w[3] == 0xe9 and (w[1] & 0xf0) == 0x40:
            n += 1                              # ARM stmdb sp!
        elif w[0] == 0x2d and w[1] == 0xe9 and (w[3] & 0xf0) == 0x40:
            n += 1                              # thumb-2 push.w
    return n


def run(kind, kgram_csv, anchor_csv, image):
    base = TEXT_BASE[kind]
    merged = {}

    for r in csv.DictReader(open(kgram_csv)):
        if r['va'] == '-':
            continue
        va = int(r['va'], 16)
        merged[va] = dict(va=r['va'], name=r['symbol'].lstrip('_'), source=r['object'],
                          method='kgram', evidence=f"score={r['score']} insns={r['insns']}")

    used = set(merged)
    for r in csv.DictReader(open(anchor_csv)):
        if r['func_va'] == '-':
            continue
        va = int(r['func_va'], 16)
        if va in used:
            continue
        name = 'sub_%x__%s' % (va, sanitize(r['string']))
        cur = merged.get(va)
        if cur and cur['method'] == 'kgram':
            continue
        merged[va] = dict(va=r['func_va'], name=name, source=r['source_object'],
                          method='anchor', evidence=r['string'][:60])

    rows = sorted(merged.values(), key=lambda r: int(r['va'], 16))
    out_csv = os.path.join(ART, f'{kind}9.0.symbols.csv')
    with open(out_csv, 'w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=['va', 'name', 'source', 'method', 'evidence'])
        w.writeheader(); w.writerows(rows)
    out_gh = os.path.join(ART, f'{kind}9.0.ghidra.txt')
    with open(out_gh, 'w') as f:
        for r in rows:
            f.write('%s %s\n' % (r['va'], r['name']))

    total = count_prologues(image)
    k = sum(1 for r in rows if r['method'] == 'kgram')
    a = sum(1 for r in rows if r['method'] == 'anchor')
    print(f'{kind}: named={len(rows)}  (k-gram {k} + anchor {a})  '
          f'estimated functions in image ~{total}  coverage ~{100*len(rows)/max(total,1):.1f}%')
    print(f'   {out_csv}')
    print(f'   {out_gh}')


run('LLB', f'{ART}/LLB9.rel.csv', f'{ART}/LLB9.anchors.csv', os.path.expanduser('~/ipsw/dec/LLB.k93.9.0.bin'))
run('iBoot', f'{ART}/iBoot9.symbols.csv', f'{ART}/iBoot9.anchors.csv', os.path.expanduser('~/ipsw/dec/iBoot.k93.9.0.bin'))
