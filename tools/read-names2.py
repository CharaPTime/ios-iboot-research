#!/usr/bin/env python3
"""二级解引用：0x9ff347dc / 0x9ff347e8 里放的应该是字符串指针"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
d = open(IMG, 'rb').read()

def word(va):
    return struct.unpack_from('<I', d, va - BASE)[0]

def cstr(va, n=48):
    off = va - BASE
    if off < 0 or off >= len(d):
        return '<oob>'
    end = d.find(b'\0', off)
    return d[off:end][:n].decode('latin1', 'replace')

for a in (0x9ff347dc, 0x9ff347e8):
    p = word(a)
    print(f'0x{a:08x} -> 0x{p:08x}  "{cstr(p)}"')
