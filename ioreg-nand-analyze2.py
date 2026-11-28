#!/usr/bin/env python3
"""精确提取 nand 节点块"""
import re

P = '/mnt/e/iOS/iboot-build/ipad34-dump/ioreg_dt.txt'
lines = open(P, encoding='latin1').read().splitlines()

idx = next(i for i, l in enumerate(lines) if '#page-bytes' in l)
# 往上找节点起始（"+-o " 或 "{")
start = idx
while start > 0 and '+-o ' not in lines[start]:
    start -= 1
end = idx
while end < len(lines) - 1 and not lines[end].strip().endswith('}'):
    end += 1
block = lines[start:end+1]

print(f'节点范围: {start}..{end}（{len(block)} 行）')
print('\n'.join(block[:70]))
