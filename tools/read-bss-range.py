#!/usr/bin/env python3
"""读 iBoot 入口处 .bss 清零用的 start/end 常量，确认 0x9FF39E20 是否在其中"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
data = open(IMG, 'rb').read()
BASE = 0x9FF00000

def word(off):
    return struct.unpack_from('<I', data, off)[0]

for pool in (0x2cc, 0x2d0, 0x2d4, 0x2d8, 0x2dc, 0x2e0, 0x2e4, 0x2e8):
    print(f'pool 0x{BASE+pool:x} -> 0x{word(pool):08x}')

bss_start = word(0x2d8)
bss_end = word(0x2dc)
print()
print(f'.bss = 0x{bss_start:08x} .. 0x{bss_end:08x}  (size 0x{bss_end-bss_start:x} = {bss_end-bss_start} bytes)')
target = 0x9ff39e20
print(f'0x{target:x} 在范围内? {bss_start <= target < bss_end}')
