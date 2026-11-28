#!/usr/bin/env python3
"""从 ioreg 导出的 IODeviceTree 里提取 nand 节点的全部属性"""
import re, struct

P = '/mnt/e/iOS/iboot-build/ipad34-dump/ioreg_dt.txt'
lines = open(P, encoding='latin1').read().splitlines()

# 找包含 nand 节点的块（从 "nand" 行往下 80 行）
start = None
for i, ln in enumerate(lines):
    if '"nand"' in ln and 'compatible' in ln.lower() or ln.strip().endswith('"nand"'):
        start = i
        break
if start is None:
    for i, ln in enumerate(lines):
        if '#page-bytes' in ln:
            start = max(0, i - 60)
            break

block = '\n'.join(lines[start:start+120]) if start is not None else ''
print('== nand 节点（前 60 行）==')
print('\n'.join(block.splitlines()[:60]))

print('\n== 关键值 ==')
for key in ('#page-bytes', '#spare-bytes', '#block-pages', '#ce-blocks',
            'logical-page-size', 'page-bits', 'block-bits', 'ppn-ftl-ver',
            'bbt-format', 'metadata-whitening', '#ce', 'vendor-type',
            'device-readid', 'ecc-correctable', 'meta-per-logical-page',
            'valid-meta-per-logical-page', 'max-transaction-size'):
    m = re.search(r'"' + re.escape(key) + r'"\s*=\s*(\S+)', block)
    print(f'  {key:32s} = {m.group(1) if m else "(未找到)"}')

m = re.search(r'"device-readid"\s*=\s*(\d+)', block)
if m:
    v = int(m.group(1))
    b = v.to_bytes((v.bit_length()+7)//8, 'big')
    print(f'\n  readid 十进制 {v} -> hex 0x{v:x} -> bytes {b.hex(" ")}')
