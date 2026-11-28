#!/usr/bin/env python3
"""
align-order: 用「链接顺序」做锚点约束的局部对齐，给 9.0 镜像补符号。

思路
----
1. 源码侧：按 Apple 的链接顺序（make 导出的 ALL_OBJS 顺序）把对象排好，每个对象内按
   地址顺序列出函数 -> 得到全局函数序列 seq_idx。
2. 镜像侧：用现有 235 个符号（k-gram + shape + 字符串锚点）作为 (seq_idx, VA) 锚点。
3. 若锚点在 VA 上基本单调，则两个锚点之间的源码函数只可能在两个锚点之间的 VA 区间内；
   于是把搜索空间从整个镜像缩到几百字节，用 shape 分数 + 少量助记符确认即可定位。
4. 段内按 seq 顺序推进，强制 VA 单调，避免交叉误配。
"""
import csv, os, re, subprocess, sys
from collections import Counter, defaultdict

OBJDUMP = "arm-none-eabi-objdump"
insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}([a-z][a-z0-9\.]*)\s*(.*)$")
sym_re = re.compile(r"^([0-9a-f]+) <([^>]+)>:$")

sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')
from importlib.machinery import SourceFileLoader
_sh = SourceFileLoader('sm', '/mnt/e/iOS/iboot-build/shape-match4.py').load_module()
shape = _sh.shape


def disasm(path):
    out = subprocess.run([OBJDUMP, '-d', path], capture_output=True, text=True).stdout
    funcs = []
    cur, shp, mns = None, [], []
    for line in out.splitlines():
        m = sym_re.match(line.strip())
        if m:
            if cur and len(shp) >= 6:
                funcs.append((cur, shp, mns))
            cur, shp, mns = m.group(2), [], []
            continue
        mi = insn_re.match(line)
        if mi:
            shp.append(shape(mi.group(3), mi.group(4)))
            mns.append(_sh.strip_width(mi.group(3).lower()))
    if cur and len(shp) >= 6:
        funcs.append((cur, shp, mns))
    return funcs


def main():
    image, text_base, objdir, linkfile, anchors_csv, out_csv = sys.argv[1:7]
    start = 0x38

    # ---- source sequence in link order ----
    seq = []   # (name, obj, shapes, mnemonics)
    for line in open(linkfile):
        obj = line.strip()
        if not obj or obj in ('ALL_OBJS', ':=') or not obj.endswith('.o'):
            continue
        name = os.path.basename(obj)[:-2]
        for fn, shp, mns in disasm(obj):
            seq.append((fn, name, shp, mns))
    print(f'source functions (link order): {len(seq)}')

    # ---- target stream ----
    tshp, tmn, taddr = _sh.target(image, 'thumb', start)
    print(f'target insns: {len(tshp)}')
    pos_of = {a: i for i, a in enumerate(taddr)}

    K = 6
    idx = defaultdict(list)
    for i in range(len(tshp) - K + 1):
        idx[tuple(tshp[i:i + K])].append(i)
    rare = {g: p for g, p in idx.items() if len(p) <= 60}

    # ---- anchors ----
    by_name = defaultdict(list)
    for s_i, (fn, obj, _, _) in enumerate(seq):
        by_name[fn].append(s_i)
    anchors = []
    for r in csv.DictReader(open(anchors_csv)):
        va = r['va']
        if va == '-':
            continue
        cands = by_name.get(r['name'])
        if not cands:
            continue
        anchors.append((cands[0], int(va, 16)))
    anchors.sort()
    # 单调性检查
    inv = sum(1 for a, b in zip(anchors, anchors[1:]) if b[1] < a[1])
    print(f'anchors: {len(anchors)}  inversions: {inv}')

    # ---- segmented search ----
    accepted = []
    seg_pairs = list(zip(anchors, anchors[1:]))
    for (s0, v0), (s1, v1) in seg_pairs:
        if s1 <= s0:
            continue
        lo, hi = pos_of.get(v0), pos_of.get(v1)
        if lo is None or hi is None or hi <= lo:
            continue
        lo_i, hi_i = lo + 1, hi          # 不含两端锚点本身
        last = lo
        for s_i in range(s0 + 1, s1):
            fn, obj, s_shp, s_mn = seq[s_i]
            if len(s_shp) > hi_i - lo_i:
                continue
            votes = Counter()
            for i in range(len(s_shp) - K + 1):
                p = rare.get(tuple(s_shp[i:i + K]))
                if p:
                    for q in p:
                        votes[q - i] += 1
            best = None
            for off, _ in votes.most_common(60):
                if off < last or off < lo_i or off + len(s_shp) > hi_i:
                    continue
                ws, wm = tshp[off:off + len(s_shp)], tmn[off:off + len(s_shp)]
                ss = sum(1 for a, b in zip(s_shp, ws) if a == b) / len(s_shp)
                es = sum(1 for a, b in zip(s_mn, wm) if a == b) / len(s_mn)
                if best is None or ss > best[0]:
                    best = (ss, es, off)
            if best and best[0] >= 0.90 and best[1] >= 0.30:
                ss, es, off = best
                accepted.append([fn, obj, len(s_shp), hex(taddr[off]),
                                 hex(text_base + taddr[off]), f'{ss:.2f}', f'{es:.2f}'])
                last = off + 1
    print(f'aligned new funcs: {len(accepted)}')
    with open(out_csv, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['symbol', 'object', 'insns', 'file_offset', 'va', 'shape_score', 'exact_score'])
        w.writerows(accepted)


if __name__ == '__main__':
    main()
