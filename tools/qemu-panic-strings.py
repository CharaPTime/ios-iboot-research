#!/usr/bin/env python3
"""读 gdb 里看到的、halt 时还留在寄存器里的字符串地址 —— 很可能就是 panic 信息"""
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

def cstr(addr, n=200):
    off = addr - BASE
    if off < 0 or off >= len(img):
        return '<out of range>'
    end = img.find(b'\0', off)
    return img[off:end][:n].decode('latin1', 'replace')

for a in (0x9ff30c08, 0x9ff3b784, 0x9ff2fd80, 0x9ff30c14, 0x9ff30bec):
    print(f'0x{a:x}: {repr(cstr(a))}')
print()
print('== .rodata 里以 "panic" 开头的字符串 ==')
i = 0
while True:
    i = img.find(b'panic', i)
    if i < 0:
        break
    end = img.find(b'\0', i)
    print(f'  0x{BASE+i:x}: {img[i:end][:120].decode("latin1", "replace")!r}')
    i += 5
