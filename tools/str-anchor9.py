#!/usr/bin/env python3
"""
str-anchor9: 用「共享字符串 + 字面量池引用」给解密后的 9.0 镜像做符号锚点。
与 k-gram 不同，它对编译器版本不敏感，只要字符串文案没变就能定位。

用法:
  str-anchor9.py <image.bin> <text_base> <objdir> [libdir...] --out <csv>
"""
import csv, glob, os, re, subprocess, sys

def strings_in(data, minlen=8):
    res = {}
    for m in re.finditer(rb'[\x20-\x7e]{%d,}' % minlen, data):
        res.setdefault(m.group(), m.start())
    return res


def src_string_map(paths):
    """string -> (object basename) —— 用 strings 扫对象/静态库"""
    out = {}
    for p in paths:
        try:
            txt = subprocess.run(['strings', '-a', '-n', '8', p],
                                 capture_output=True, timeout=60).stdout
        except Exception:
            continue
        for line in txt.split(b'\n'):
            if len(line) >= 8:
                out.setdefault(line, os.path.basename(p))
    return out


def prologue_before(blob, pos, window=0x1200):
    lo = max(0, pos - window)
    for i in range(pos, lo, -2):
        if i % 2:
            continue
        w = blob[i:i + 4]
        if len(w) < 4:
            break
        # ARM: stmdb sp! = 0xe92d4xxx  (bytes xx 4x 2d e9) at word alignment
        if i % 4 == 0 and w[2] == 0x2d and w[3] == 0xe9 and (w[1] & 0xf0) == 0x40:
            return i
        # Thumb-2: 2d e9 xx 4x
        if w[0] == 0x2d and w[1] == 0xe9 and (w[3] & 0xf0) == 0x40:
            return i
        # Thumb 16-bit push {..,lr} = 0xb5xx
        if w[1] == 0xb5:
            return i
    return None


def main():
    image, text_base, objdir = sys.argv[1], int(sys.argv[2], 0), sys.argv[3]
    libdirs = [a for a in sys.argv[4:] if a != '--out']
    out_csv = sys.argv[sys.argv.index('--out') + 1]
    blob = open(image, 'rb').read()
    img_strings = strings_in(blob)

    paths = glob.glob(os.path.join(objdir, '**', '*.o'), recursive=True)
    for d in libdirs:
        paths += glob.glob(os.path.join(d, '**', '*.a'), recursive=True)
    smap = src_string_map(paths)
    shared = sorted(set(smap) & set(img_strings))
    print(f'{os.path.basename(image)}: image strings={len(img_strings)} '
          f'source strings={len(smap)} shared={len(shared)}')

    rows = []
    for s in shared:
        off = img_strings[s]
        va = text_base + off
        needle = va.to_bytes(4, 'little')
        hits, start = [], 0
        while True:
            i = blob.find(needle, start)
            if i < 0:
                break
            hits.append(i)
            start = i + 1
        for r in hits[:3]:
            fn = prologue_before(blob, r)
            rows.append([s.decode('latin1')[:80], smap[s], hex(va), hex(text_base + r),
                         hex(text_base + fn) if fn else '-'])
    with open(out_csv, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['string', 'source_object', 'string_va', 'ref_va', 'func_va'])
        w.writerows(rows)
    print(f'  anchors: {len(rows)} rows ({len({r[4] for r in rows if r[4] != "-"})} distinct functions) -> {out_csv}')


if __name__ == '__main__':
    main()
