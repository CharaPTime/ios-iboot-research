#!/usr/bin/env python3
"""分析 Ghidra 导出的函数表：热门函数 + 关键地址落在哪个函数里"""
import sys

PATH = '/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt'
funcs = []
for line in open(PATH):
    line = line.strip()
    if not line or line.startswith('#'):
        continue
    parts = line.split()
    if len(parts) >= 4:
        funcs.append((int(parts[0], 16), parts[1], int(parts[2]), int(parts[3])))

print(f'函数总数: {len(funcs)}')
print('\n== 被调用最多的 20 个（疑似库函数）==')
for addr, name, size, callers in sorted(funcs, key=lambda x: -x[3])[:20]:
    print(f'  0x{addr:08x} {name:20s} size={size:5d} callers={callers}')

def find(addr):
    best = None
    for a, n, s, c in funcs:
        if a <= addr < a + max(s, 4):
            if best is None or a > best[0]:
                best = (a, n, s, c)
    return best

print('\n== 关键地址属于哪个函数 ==')
for label, addr in (('nand0 xref', 0x9ff192f0),
                    ('env 注册块', 0x9ff192b8),
                    ('nand xref', 0x9ff0c7bc),
                    ('boot-device xref', 0x9ff0082c),
                    ('扫描循环', 0x9ff102fc),
                    ('udivdi3', 0x9ff34410)):
    f = find(addr)
    print(f'  0x{addr:08x} ({label}) -> ' +
          (f'0x{f[0]:08x} {f[1]} size={f[2]} callers={f[3]}' if f else '<未识别>'))
