#!/usr/bin/env python3
"""在 iPad 4 iBoot 里找 NAND/FTL/VFL 相关字符串及其引用"""
import struct, re

P = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin'
BASE = 0x9FF00000
d = open(P, 'rb').read()

pats = [rb'AppleNAND', rb'FTL', rb'VFL', rb'PPN', rb'ppn', rb'syscfg', rb'SysCfg',
        rb'NAND', rb'bnand', rb'FIL', rb'BlockZero', rb'BBT']
found = {}
for pat in pats:
    for m in re.finditer(pat, d):
        s = d[m.start():m.start()+48].split(b'\0')[0]
        try:
            txt = s.decode('latin1')
        except Exception:
            continue
        if len(txt) < 4:
            continue
        va = BASE + m.start()
        found.setdefault(txt, []).append(va)

print('== 找到的字符串（前 30 个）==')
for txt, addrs in list(found.items())[:30]:
    print(f'  0x{addrs[0]:08x}  {txt[:60]!r}')

# 对最像的字符串做字面量引用扫描
cands = [t for t in found if any(k in t for k in ('FTL', 'VFL', 'PPN', 'syscfg', 'SysCfg', 'NAND'))]
print('\n== 引用扫描 ==')
for txt in cands[:10]:
    va = found[txt][0]
    needle = struct.pack('<I', va)
    refs, s = [], 0
    while True:
        i = d.find(needle, s)
        if i < 0:
            break
        refs.append(BASE + i)
        s = i + 1
    print(f'  0x{va:08x} {txt[:40]!r}: {len(refs)} 处 {[hex(r) for r in refs[:4]]}')
