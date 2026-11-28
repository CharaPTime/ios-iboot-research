#!/usr/bin/env python3
"""在 iPad 2 (4.3) 镜像里找引用 blockdev 链表头 0x9ff39e20 的代码 -> 定位 register_blockdev"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

for target in (0x9ff39e20, 0x9ff39e1c, 0x9ff39e24):
    needle = struct.pack('<I', target)
    hits, start = [], 0
    while True:
        i = data.find(needle, start)
        if i < 0:
            break
        hits.append(BASE + i)
        start = i + 1
    print(f'0x{target:x}: {len(hits)} 处 {[hex(h) for h in hits[:8]]}')
