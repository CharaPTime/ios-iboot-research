#!/usr/bin/env python3
"""找引用 'platform_irq' 字符串的代码，定位它 panic 的条件"""
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()
va = 0x9ff2c11c
needle = struct.pack('<I', va)
refs, start = [], 0
while True:
    i = img.find(needle, start)
    if i < 0:
        break
    refs.append(BASE + i)
    start = i + 1
print('literal refs to "platform_irq":', [hex(r) for r in refs])
