#!/usr/bin/env python3
"""解码 iPad 4 halt 现场里的字符串（镜像已搬到 0xbff00000，文件偏移 = addr-0xbff00000）"""
IMG = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = open(IMG, 'rb').read()

def cstr(off, n=200):
    if off < 0 or off >= len(data):
        return '<oob>'
    end = data.find(b'\0', off)
    return data[off:end][:n].decode('latin1', 'replace')

for name, addr in (('r4', 0xbff3e0f5), ('r5', 0xbff49414), ('r6', 0xbff5151c)):
    print(f'{name} 0x{addr:x}: {cstr(addr - 0xbff00000)!r}')
print()
print('== 0x3e0e0 附近字符串表 ==')
off = 0x3e0e0
for _ in range(12):
    end = data.find(b'\0', off)
    if end < 0:
        break
    s = data[off:end]
    if len(s) >= 4 and all(32 <= c < 127 for c in s):
        print(f'  0x{off:06x}: {s.decode("latin1")!r}')
    off = end + 1
