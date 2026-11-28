#!/usr/bin/env python3
"""
str-anchor: 用「共享字符串 + 字面量池引用」在无符号固件里定位代码锚点。

思路（不需要反汇编匹配，跨版本也能用）：
  1) 从源码对象 .rodata 里取出字符串，与固件里的字符串求交（完全相同才算）；
  2) 每个共享字符串在固件里的地址 = TEXT_BASE + 文件偏移；
  3) 在固件里搜 4 字节小端 == 该地址的"字面量池"条目 → 就是引用它的代码位置；
  4) 从引用位置往前找最近的函数序言（push/stmdb sp!），估出函数起始地址。

输出 CSV: string, string_va, ref_offset, ref_va, func_offset_guess, func_va_guess
"""
import csv, glob, os, re, subprocess, sys

TEXT_BASE = 0x9FF00000
BIN = sys.argv[1] if len(sys.argv) > 1 else '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
OBJDIR = sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG')
OUT = sys.argv[3] if len(sys.argv) > 3 else '/tmp/str-anchors.csv'

blob = open(BIN, 'rb').read()


def strings_with_offsets(data, minlen=10):
    res = {}
    for m in re.finditer(rb'[\x20-\x7e]{%d,}' % minlen, data):
        res.setdefault(m.group(), m.start())
    return res


def rodata_strings(obj):
    txt = subprocess.run(['arm-none-eabi-readelf', '-S', '-W', obj], capture_output=True, text=True).stdout
    data = open(obj, 'rb').read()
    for line in txt.splitlines():
        f = line.split()
        if len(f) >= 7 and '.rodata' in f[1]:
            off, size = int(f[4], 16), int(f[5], 16)
            return data[off:off + size]
    return b''


fw_strings = strings_with_offsets(blob)
src_strings = set()
for obj in glob.glob(os.path.join(OBJDIR, '**', '*.o'), recursive=True):
    for m in re.finditer(rb'[\x20-\x7e]{10,}', rodata_strings(obj)):
        src_strings.add(m.group())

shared = sorted(src_strings & set(fw_strings))
print(f'shared strings: {len(shared)}')


def prologue_before(pos, window=0x1000):
    """nearest preceding function prologue (ARM or Thumb-2)"""
    lo = max(0, pos - window)
    best = None
    for i in range(pos, lo, -2):
        if i + 4 <= len(blob) and i % 2 == 0:
            w = blob[i:i + 4]
            # ARM: stmdb sp!,{...,lr} = 0xe92d4xxx  (bytes xx 4x 2d e9, word aligned)
            if i % 4 == 0 and w[2] == 0x2d and w[3] == 0xe9 and (w[1] & 0xf0) == 0x40:
                best = i
                break
            # Thumb-2: 0xe92d 4xxx as halfwords (2d e9 xx 4x)
            if w[0] == 0x2d and w[1] == 0xe9 and (w[3] & 0xf0) == 0x40:
                best = i
                break
            # Thumb 16-bit push {..,lr} = 0xb5xx
            if w[1] == 0xb5:
                best = i
                break
    return best


rows = []
for s in shared:
    off = fw_strings[s]
    va = TEXT_BASE + off
    needle = va.to_bytes(4, 'little')
    refs = []
    start = 0
    while True:
        i = blob.find(needle, start)
        if i < 0:
            break
        refs.append(i)
        start = i + 1
    for r in refs[:4]:
        fn = prologue_before(r)
        rows.append([s.decode('latin1')[:70], hex(va), hex(r), hex(TEXT_BASE + r),
                     hex(fn) if fn else '-', hex(TEXT_BASE + fn) if fn else '-'])

with open(OUT, 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['string', 'string_va', 'ref_offset', 'ref_va', 'func_offset', 'func_va'])
    w.writerows(rows)

print(f'anchors: {len(rows)} rows -> {OUT}')
for r in rows[:14]:
    print('  %-58s str=%s ref=%s fn=%s' % (r[0][:58], r[1], r[3], r[5]))
