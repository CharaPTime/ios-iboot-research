#!/usr/bin/env python3
"""在 Ghidra 函数表里找包含指定地址的函数"""
PATH = '/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt'
funcs = []
for line in open(PATH):
    line = line.strip()
    if not line or line.startswith('#'):
        continue
    p = line.split()
    if len(p) >= 4:
        funcs.append((int(p[0], 16), p[1], int(p[2]), int(p[3])))

for target in (0x9ff09b66, 0x9ff09ba4, 0x9ff091dc, 0x9ff024ba):
    hit = None
    for a, n, s, c in funcs:
        if a <= target < a + max(s, 4):
            if hit is None or a > hit[0]:
                hit = (a, n, s, c)
    print(f'0x{target:08x} -> ' + (f'0x{hit[0]:08x} {hit[1]} size={hit[2]} callers={hit[3]}' if hit else '<未识别>'))
