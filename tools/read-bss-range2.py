#!/usr/bin/env python3
"""入口处的字面量池在 0x9ff00310 附近（反汇编偏移是相对 0x40 起的块）"""
import struct
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
data = open(IMG, 'rb').read()
BASE = 0x9FF00000

def word(off):
    return struct.unpack_from('<I', data, off)[0]

for chunk_off in (0x2cc, 0x2d0, 0x2d4, 0x2d8, 0x2dc, 0x2e0, 0x2e4, 0x2e8):
    fo = 0x40 + chunk_off
    print(f'0x{BASE+fo:x} -> 0x{word(fo):08x}')

bss_start = word(0x40 + 0x2d8)
bss_end = word(0x40 + 0x2dc)
print()
print(f'.bss = 0x{bss_start:08x} .. 0x{bss_end:08x} (0x{bss_end-bss_start:x} bytes)')
for t in (0x9ff39e20,):
    print(f'0x{t:x} 在范围内? {bss_start <= t < bss_end}')
