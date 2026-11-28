#!/usr/bin/env python3
"""解析 0x9ff024ba 处轮询的寄存器地址"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

for site, imm in ((0x9ff024ba, 0x24), (0x9ff0f2ec, 0x10)):
    pool = ((site + 4) & ~3) + imm
    val = struct.unpack_from('<I', data, pool - BASE)[0]
    print(f'0x{site:x}: pool 0x{pool:x} -> 0x{val:08x}')
