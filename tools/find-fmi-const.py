#!/usr/bin/env python3
"""4.3 的 iBoot 里到底有没有 FMI 基址常量？有 -> 驱动被编译进来了。"""
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

for name, val in (('FMI0 0x31200000', 0x31200000),
                  ('FMC_ON 0x40000', 0x40000),
                  ('FMI0+FMC 0x31600000', 0x31600000)):
    needle = struct.pack('<I', val)
    hits, start = [], 0
    while True:
        i = img.find(needle, start)
        if i < 0:
            break
        hits.append(BASE + i)
        start = i + 1
    print(f'{name}: {len(hits)} 处 {[hex(h) for h in hits[:6]]}')
