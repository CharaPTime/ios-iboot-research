#!/usr/bin/env python3
"""找引用 syscfg entries 变量（0x9ff3b5ec）与 dev 变量（0x9ff3b5e8）的代码"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
d = open(IMG, 'rb').read()

for label, va in (('entries 变量', 0x9ff3b5ec), ('dev 变量', 0x9ff3b5e8)):
    needle = struct.pack('<I', va)
    hits, s = [], 0
    while True:
        i = d.find(needle, s)
        if i < 0:
            break
        hits.append(BASE + i)
        s = i + 1
    print(f'{label} 0x{va:08x}: {len(hits)} 处 {[hex(h) for h in hits[:8]]}')
