#!/usr/bin/env python3
"""对比 ELF 与 .bin 的字节，确认 .bin 是否按 vaddr 布局"""
import struct
elf = '/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot'
b   = '/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot.bin'
d = open(b, 'rb').read()
e = open(elf, 'rb').read()

print('bin size =', hex(len(d)))
for off in (0x0, 0x20, 0x5f0, 0x7270, 0xeda8):
    print(f'bin[0x{off:x}] = {d[off:off+8].hex()}')

# ELF .text 在文件偏移 0x10000
print('elf text[0:8]  =', e[0x10000:0x10008].hex())
idx = 0x10000 + 0x5f0
print(f'elf @vaddr 0x5f0 = {e[idx:idx+8].hex()}')
