#!/usr/bin/env python3
"""看 iPad 4 DeviceTree 的头部结构"""
P = '/home/dev/ipsw/ipad4/DeviceTree.bin'
d = open(P, 'rb').read()

def show(off, n=0x100):
    seg = d[off:off+n]
    for i in range(0, len(seg), 16):
        chunk = seg[i:i+16]
        hexs = ' '.join(f'{b:02x}' for b in chunk)
        text = ''.join(chr(b) if 32 <= b < 127 else '.' for b in chunk)
        print(f'{off+i:06x}  {hexs:<47}  {text}')

import struct
print('u32[0..4] =', [struct.unpack_from('<I', d, i*4)[0] for i in range(4)])
print()
show(0, 0x80)
