#!/usr/bin/env python3
"""解码 iPad 4 进入 panic 前用的格式化字符串"""
IMG = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = open(IMG, 'rb').read()

def cstr(va, n=200):
    off = va - 0xbff00000
    if off < 0 or off >= len(data):
        return '<oob>'
    end = data.find(b'\0', off)
    return data[off:end][:n].decode('latin1', 'replace')

for va in (0xbff42919, 0xbff49414):
    print(f'0x{va:08x}: {cstr(va)!r}')
print()
print('== 0x42900 附近 ==')
off = 0x428e0
while off < 0x42980:
    end = data.find(b'\0', off)
    if end < 0:
        break
    s = data[off:end]
    if len(s) >= 3 and all(32 <= c < 127 for c in s):
        print(f'  0x{off:06x}: {s.decode("latin1")!r}')
    off = end + 1
