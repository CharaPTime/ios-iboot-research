#!/usr/bin/env python3
"""
anchors3: 用「字符串集合的 Jaccard 相似度」把源码函数匹配到镜像函数窗口。

1) 源码侧：函数 -> 引用到的字符串集合（复用 anchors2 的字面量池解析）
2) 镜像侧：字符串引用点 -> 最近的函数序言 -> 窗口；得到 窗口 -> 字符串集合
3) 对每个源码函数，在"至少共享 1 个字符串"的窗口里找 Jaccard 最高者，
   Jaccard >= 0.6 且领先第二名一定幅度才接受。
"""
import os, re, sys, glob
from collections import defaultdict

sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')
from importlib.machinery import SourceFileLoader
a2 = SourceFileLoader('a2', '/mnt/e/iOS/iboot-build/anchors2.py').load_module()


def image_windows(blob, text_base):
    """窗口起始 -> 引用到的字符串集合；“字符串”用镜像里的偏移标识"""
    win = defaultdict(set)
    for m in re.finditer(rb'[\x20-\x7e]{8,}', blob):
        s = m.group()
        va = text_base + m.start()
        needle = va.to_bytes(4, 'little')
        start = 0
        while True:
            i = blob.find(needle, start)
            if i < 0:
                break
            f0 = a2.prologue_before(blob, i)
            if f0 is not None:
                win[f0].add(s)
            start = i + 1
    return win


def main():
    objdir, image, text_base, out_csv = sys.argv[1], sys.argv[2], int(sys.argv[3], 0), sys.argv[4]
    blob = open(image, 'rb').read()
    win = image_windows(blob, text_base)
    print(f'image windows: {len(win)}')

    # 源码函数 -> 字符串集合
    fn_strings, fn_obj = defaultdict(set), {}
    for obj in sorted(glob.glob(os.path.join(objdir, '**', '*.o'), recursive=True)):
        secs = a2.sections(obj)
        buf = open(obj, 'rb').read()
        funcs = a2.funcsyms(obj)
        if not funcs:
            continue
        pools = a2.pool_refs(obj)
        for off, sym, addend in a2.relocs(obj):
            sec = secs.get(sym)
            if not sec:
                continue
            s = a2.cstr(buf, sec[0] + addend)
            if not s:
                continue
            owners = set()
            # (a) 重定位直接落在指令上（movw/movt 物化地址的情形）
            for name, val, size in funcs:
                if val <= off < val + size:
                    owners.add(name)
            # (b) 重定位落在字面量池里（ldr rX,[pc,#imm] 的情形）
            for insn_addr in pools.get(off, []):
                for name, val, size in funcs:
                    if val <= insn_addr < val + size:
                        owners.add(name)
                        break
            for name in owners:
                fn_strings[name].add(s.encode('latin1'))
                fn_obj[name] = os.path.basename(obj)[:-2]
    print(f'source functions with string sets: {len(fn_strings)}')

    rows = []
    for fn, ss in sorted(fn_strings.items()):
        if not ss:
            continue
        scores = []
        for f0, ws in win.items():
            inter = len(ss & ws)
            if not inter:
                continue
            union = len(ss | ws)
            scores.append((inter / union, f0, inter))
        if not scores:
            continue
        scores.sort(reverse=True)
        best = scores[0]
        second = scores[1][0] if len(scores) > 1 else 0
        if best[0] >= 0.6 and best[0] - second >= 0.15:
            rows.append([fn, fn_obj.get(fn, '?'), hex(text_base + best[1]),
                         f'{best[0]:.2f}', best[2]])

    with open(out_csv, 'w', newline='') as f:
        w = __import__('csv').writer(f)
        w.writerow(['function', 'object', 'func_va', 'jaccard', 'shared'])
        w.writerows(rows)
    print(f'anchors: {len(rows)} -> {out_csv}')


if __name__ == '__main__':
    main()
