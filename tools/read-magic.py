#!/usr/bin/env python3
"""读 FUN_9ff16844 里比较的魔数等常量"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

def word(va):
    return struct.unpack_from('<I', data, va - BASE)[0]

def cstr(va, n=48):
    off = va - BASE
    end = data.find(b'\0', off)
    return data[off:end][:n].decode('latin1', 'replace')

for label, va in (('DAT_9ff168ac (魔数)', 0x9ff168ac),
                  ('DAT_9ff168a8', 0x9ff168a8),
                  ('DAT_9ff168b0 (字符串?)', 0x9ff168b0),
                  ('DAT_9ff168b4', 0x9ff168b4)):
    v = word(va)
    print(f'{label}: 0x{v:08x}' + (f'  "{cstr(v)}"' if 0x9ff00000 <= v < 0x9ff38000 else ''))
