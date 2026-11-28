#!/usr/bin/env python3
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

def cstr(a, n=200):
    off = a - BASE
    if off < 0 or off >= len(img):
        return '<oob>'
    end = img.find(b'\0', off)
    return img[off:end][:n].decode('latin1', 'replace')

for a in (0x9ff30bc0, 0x9ff309f8):
    print(f'0x{a:x}: {cstr(a)!r}')
