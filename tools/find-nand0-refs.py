#!/usr/bin/env python3
"""找引用 "nand0" 字符串的代码"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
data = open(IMG, 'rb').read()
BASE = 0x9FF00000
target = 0x9ff310e8
needle = struct.pack('<I', target)
hits, start = [], 0
while True:
    i = data.find(needle, start)
    if i < 0:
        break
    hits.append(BASE + i)
    start = i + 1
print(f'"nand0" 被引用于: {[hex(h) for h in hits]}')
print()
off = 0x310e8
end = data.find(b'\0', off)
print('字符串上下文:', data[off-32:end+32])
