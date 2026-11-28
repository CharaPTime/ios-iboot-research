#!/usr/bin/env python3
"""读 FreeiBoot 入口的常量池（0x300-0x340）"""
import struct
p = '/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot.bin'
d = open(p, 'rb').read()
for off in range(0x300, 0x340, 4):
    v = struct.unpack_from('<I', d, off)[0]
    print(f'0x{off:03x}: 0x{v:08x}')
