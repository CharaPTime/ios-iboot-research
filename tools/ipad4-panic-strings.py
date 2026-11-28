#!/usr/bin/env python3
"""还原 iPad 4 panic 前打印的字符串"""
import struct

F = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin'
BASE = 0x9FF00000          # 文件基址（运行时 = +0x2000000）
d = open(F, 'rb').read()

def cstr(va):
    off = va - BASE
    if off < 0 or off >= len(d):
        return '<oob>'
    end = d.find(b'\0', off)
    return d[off:end][:100].decode('latin1', 'replace')

# 找出 0xbff22000-0xbff22090 里的 ldr rX,[pc,#imm] 及其目标字面量
print('== 0xbff22000-0xbff22090 的 pc 相对加载 ==')
off0, off1 = 0x22000, 0x22090
for off in range(off0, min(off1, len(d)) - 4, 2):
    hw = struct.unpack_from('<H', d, off)[0]
    # Thumb: 01001 Rt 1111 imm8  (LDR Rt,[PC,#imm*4])
    if (hw & 0xF800) == 0x4800:
        rt = (hw >> 8) & 0x7
        imm = (hw & 0xFF) * 4
        pc = BASE + off + 4
        lit = (pc + imm) & ~3
        val = struct.unpack_from('<I', d, lit - BASE)[0] if 0 <= lit - BASE < len(d) - 4 else 0
        va_runtime = 0xBFF00000 + (off)
        print(f'  0x{va_runtime:08x}: ldr r{rt}, [pc,#{imm}] -> 0x{lit:08x} = 0x{val:08x}  {cstr(val)!r}')
