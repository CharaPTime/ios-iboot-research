#!/usr/bin/env python3
"""读 FUN_9ff00aec 里两次 lookup 用的名字指针"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
d = open(IMG, 'rb').read()

def word(va):
    return struct.unpack_from('<I', d, va - BASE)[0]

def cstr(va, n=48):
    off = va - BASE
    end = d.find(b'\0', off)
    return d[off:end][:n].decode('latin1', 'replace')

for label, va in (('DAT_9ff00b1c', 0x9ff00b1c), ('DAT_9ff00b20', 0x9ff00b20)):
    p = word(va)
    s = cstr(p) if BASE <= p < BASE + len(d) else '<oob>'
    print(f'{label}: ptr=0x{p:08x}  "{s}"')
