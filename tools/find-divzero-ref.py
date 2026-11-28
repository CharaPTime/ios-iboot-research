#!/usr/bin/env python3
"""在镜像里找引用 "Divide by zero" 字符串的代码位置，从而定位 __udivdi3 的函数体"""
import struct
IMG = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = open(IMG, 'rb').read()
BASE = 0xbff00000

needle = struct.pack('<I', 0xbff42919)
hits = []
start = 0
while True:
    i = data.find(needle, start)
    if i < 0:
        break
    hits.append(i)
    start = i + 1
print('引用 "Divide by zero" 的字面量位置:', [hex(h) for h in hits])
for h in hits:
    print(f'  0x{BASE+h:x} (文件偏移 0x{h:x})')
