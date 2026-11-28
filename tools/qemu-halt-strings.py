#!/usr/bin/env python3
"""读出 halt 之前那几条 ldr r0,[pc,#imm] 引用的字符串，看 iBoot 到底在报什么错"""
import struct

BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

def word(addr):
    off = addr - BASE
    return struct.unpack('<I', img[off:off + 4])[0]

def cstr(addr, n=160):
    off = addr - BASE
    end = img.find(b'\0', off)
    return img[off:end][:n].decode('latin1', 'replace')

# 0x9ff18194 / 0x9ff1819c / 0x9ff181a0 是三条 ldr 的池子
for site, imm in ((0x9ff1816a, 40), (0x9ff18152, 72), (0x9ff1815e, 64)):
    # Thumb: 池地址 = align(site+4,4) + imm
    pool = ((site + 4) & ~3) + imm
    target = word(pool)
    print(f'0x{site:x}: ldr r0, [pc, #{imm}] -> pool 0x{pool:x} -> 0x{target:x}')
    print('   string:', repr(cstr(target)))
    print()

# 0x1dad8 里的两条池子
for pool in (0x9ff1db84, 0x9ff1db88):
    t = word(pool)
    print(f'pool 0x{pool:x} -> 0x{t:x} : {repr(cstr(t))}')
