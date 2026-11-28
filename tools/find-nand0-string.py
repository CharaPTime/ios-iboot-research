#!/usr/bin/env python3
"""在 iPad 2 镜像里找 "nand0" 等块设备名，定位它们被引用的代码"""
IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
data = open(IMG, 'rb').read()
BASE = 0x9FF00000

for name in (b'nand0', b'nand', b'nvram', b'ramdisk', b'bdev'):
    idx = []
    start = 0
    while True:
        i = data.find(name, start)
        if i < 0:
            break
        idx.append(i)
        start = i + 1
    print(f'{name!r}: {len(idx)} 处 ' + ', '.join(f'0x{BASE+i:x}' for i in idx[:6]))
