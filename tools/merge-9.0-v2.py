#!/usr/bin/env python3
"""merge-9.0 v2: 合并 k-gram + shape + 字符串锚点，输出最终符号表与覆盖率。"""
import csv, os, re, sys

ART = '/mnt/e/iOS/iboot-build/artifacts'
TEXT_BASE = {'LLB': 0x34000000, 'iBoot': 0x9FF00000}


def sanitize(s):
    return (re.sub(r'[^0-9A-Za-z_]+', '_', s).strip('_') or 'str')[:40]


def count_prologues(path):
    blob = open(path, 'rb').read()
    n = 0
    for i in range(0, len(blob) - 4, 2):
        w = blob[i:i + 4]
        if w[1] == 0xb5:
            n += 1
        elif i % 4 == 0 and w[2] == 0x2d and w[3] == 0xe9 and (w[1] & 0xf0) == 0x40:
            n += 1
        elif w[0] == 0x2d and w[1] == 0xe9 and (w[3] & 0xf0) == 0x40:
            n += 1
    return n


def run(kind, kgram, shape, anchors, image):
    merged = {}
    stats = {'kgram': 0, 'shape': 0, 'anchor': 0}

    def add(va_hex, name, obj, method, ev):
        va = int(va_hex, 16)
        if va in merged:
            return
        merged[va] = dict(va=va_hex, name=name.lstrip('_'), source=obj, method=method, evidence=ev)
        stats[method] += 1

    for r in csv.DictReader(open(kgram)):
        if r['va'] != '-':
            add(r['va'], r['symbol'], r['object'], 'kgram', f"score={r['score']}")
    for r in csv.DictReader(open(shape)):
        if r['va'] != '-':
            add(r['va'], r['symbol'], r['object'], 'shape',
                f"shape={r['shape_score']} exact={r['exact_score']}")
    for r in csv.DictReader(open(anchors)):
        if r['func_va'] == '-':
            continue
        va = int(r['func_va'], 16)
        if va in merged:
            continue
        add(r['func_va'], 'sub_%x__%s' % (va, sanitize(r['string'])), r['source_object'],
            'anchor', r['string'][:60])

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
    print(f'{kind}: named={len(rows)} (k-gram {stats["kgram"]} + shape {stats["shape"]} '
          f'+ anchor {stats["anchor"]})  估计函数 ~{total}  覆盖率 ~{100*len(rows)/max(total,1):.0f}%')
    print(f'   {out_csv}  /  {out_gh}')


run('LLB', f'{ART}/LLB9.rel.csv', f'{ART}/LLB9.shape.csv', f'{ART}/LLB9.anchors.csv',
    os.path.expanduser('~/ipsw/dec/LLB.k93.9.0.bin'))
run('iBoot', f'{ART}/iBoot9.symbols.csv', f'{ART}/iBoot9.shape.csv', f'{ART}/iBoot9.anchors.csv',
    os.path.expanduser('~/ipsw/dec/iBoot.k93.9.0.bin'))
