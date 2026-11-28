#!/usr/bin/env python3
import struct
p = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
d = open(p, 'rb').read()
for off in (0x20678, 0x2067c, 0x20680, 0x20688, 0x2068c):
    w = struct.unpack_from('<I', d, off)[0]
    print(f'0x{0x9FF00000+off:08x}: bytes={d[off:off+4].hex()}  word=0x{w:08x}')
print()
print('期望 nop.w 0xF3AF8000，内存字节应为 00 80 af f3')
