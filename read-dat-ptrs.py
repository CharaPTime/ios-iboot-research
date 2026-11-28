#!/usr/bin/env python3
"""读 Ghidra 反编译里出现的 DAT_ 字面量，找出 blockdev 链表头与 name 偏移"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

def word(va):
    off = va - BASE
    return struct.unpack_from('<I', data, off)[0]

for label, va in (('DAT_9ff1b338 (register 里的链表头)', 0x9ff1b338),
                  ('DAT_9ff1b988 (lookup 里的链表头)', 0x9ff1b988),
                  ('DAT_9ff10334 (0x54 数组基址)', 0x9ff10334),
                  ('DAT_9ff0c950', 0x9ff0c950),
                  ('DAT_9ff0c954', 0x9ff0c954)):
    print(f'{label}: 0x{word(va):08x}')
