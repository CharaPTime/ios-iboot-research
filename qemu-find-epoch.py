#!/usr/bin/env python3
"""找引用 'Epoch Mismatch' / 'miu_init' 字符串的代码位置，定位真正的 epoch 比较点"""
import re, struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

for name, off in (("miu_init", 0x30c08), ("Epoch Mismatch", 0x30bec)):
    va = BASE + off
    needle = va.to_bytes(4, 'little')
    refs, start = [], 0
    while True:
        i = img.find(needle, start)
        if i < 0:
            break
        refs.append(i)
        start = i + 1
    print(f'{name}: string @0x{va:x}, literal refs: {[hex(BASE+r) for r in refs]}')
