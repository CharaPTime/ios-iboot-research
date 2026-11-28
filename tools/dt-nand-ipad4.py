#!/usr/bin/env python3
"""在 iPad 4 的 DeviceTree 里找 nand / fmi 节点与几何属性"""
import struct

P = '/home/dev/ipsw/ipad4/DeviceTree.bin'
import os
if not os.path.exists(P):
    P = '/mnt/e/iOS/ipad4-4.3/out/DeviceTree.bin'
d = open(P, 'rb').read()
print('DeviceTree:', P, len(d), 'bytes')
print('magic:', d[:4])

# 直接在二进制里搜关键词
kws = [b'nand', b'AppleNAND', b'fmi', b'geometry', b'ppn', b'syscfg', b'apple,nand']
for kw in kws:
    hits, s = [], 0
    while True:
        i = d.find(kw, s)
        if i < 0:
            break
        hits.append(i)
        s = i + 1
        if len(hits) >= 5:
            break
    print(f'{kw!r}: ' + (', '.join(hex(h) for h in hits) if hits else '未找到'))
