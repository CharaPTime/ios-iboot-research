#!/usr/bin/env python3
"""读 iPad 4 panic 块引用的字符串（镜像搬到 0xbff00000，文件偏移 = addr - 0xbff00000）"""
import struct
IMG = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = open(IMG, 'rb').read()

def word(off):
    return struct.unpack_from('<I', data, off)[0]

def cstr_addr(va, n=160):
    off = va - 0xbff00000
    if off < 0 or off >= len(data):
        return '<oob>'
    end = data.find(b'\0', off)
    return data[off:end][:n].decode('latin1', 'replace')

for pool in (0x220a0, 0x220a4, 0x220a8):
    va = word(pool)
    print(f'pool 0x{pool:x} -> 0x{va:08x}: {cstr_addr(va)!r}')
