#!/usr/bin/env python3
"""还原 iPad 4 panic 前打印的字符串（修正地址换算）"""
import struct

F = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin'
d = open(F, 'rb').read()
FILE_BASE = 0x9FF00000
RUN_BASE  = 0xBFF00000

def cstr(val):
    if RUN_BASE <= val < RUN_BASE + len(d):
        off = val - RUN_BASE
    elif FILE_BASE <= val < FILE_BASE + len(d):
        off = val - FILE_BASE
    else:
        return '<oob>'
    end = d.find(b'\0', off)
    return d[off:end][:80].decode('latin1', 'replace')

lits = {
    0x9ff22098: None, 0x9ff2209c: None, 0x9ff220a0: None,
    0x9ff220a4: None, 0x9ff220a8: None,
}
print('== panic 前用到的字面量 ==')
for lit in lits:
    val = struct.unpack_from('<I', d, lit - FILE_BASE)[0]
    print(f'  {hex(lit)} = 0x{val:08x}  {cstr(val)!r}')
