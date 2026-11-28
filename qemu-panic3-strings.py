#!/usr/bin/env python3
"""解码这次 halt 的 panic 现场里 r5 指向的字符串"""
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

def cstr(addr, n=200):
    off = addr - BASE
    if off < 0 or off >= len(img):
        return '<out of range>'
    end = img.find(b'\0', off)
    return img[off:end][:n].decode('latin1', 'replace')

for a in (0x9ff2c11c, 0x9ff3b784):
    print(f'0x{a:x}: {cstr(a)!r}')
print()
print('== 0x9ff2c0e0..0x9ff2c160 附近的字符串 ==')
off = 0x2c0e0
while off < 0x2c160:
    end = img.find(b'\0', off)
    if end < 0:
        break
    s = img[off:end]
    if len(s) >= 4 and all(32 <= c < 127 for c in s):
        print(f'  0x{BASE+off:x}: {s.decode("latin1")!r}')
    off = end + 1
