#!/usr/bin/env python3
"""解析 syscfg 条目读取函数的字面量池"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
d = open(IMG, 'rb').read()

def word(va):
    return struct.unpack_from('<I', d, va - BASE)[0]

for va in (0x9ff167a4, 0x9ff167a8, 0x9ff167ac, 0x9ff167b0):
    v = word(va)
    desc = ''
    if BASE <= v < BASE + len(d):
        desc = f' (指向镜像内 0x{v:08x})'
    print(f'0x{va:08x} -> 0x{v:08x}{desc}')
