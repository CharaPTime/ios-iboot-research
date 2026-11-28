#!/usr/bin/env python3
"""解析 0x9ff0f5a0 处 ldr r3,[pc,#0x1cc] 的池子值，看看它在等哪个寄存器"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

site = 0x9ff0f5a0
imm = 0x1cc
pool = ((site + 4) & ~3) + imm
val = struct.unpack_from('<I', data, pool - BASE)[0]
print(f'指令 @0x{site:x}  ldr r3,[pc,#0x{imm:x}]  -> pool 0x{pool:x} = 0x{val:08x}')
