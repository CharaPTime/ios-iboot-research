#!/usr/bin/env python3
"""4.3 的 DeviceTree 里 fmi 节点用什么地址？"""
import struct, re

PATH = '/mnt/e/iOS/ipad2-4.3/out/DeviceTree.dec'
data = open(PATH, 'rb').read()
print('size:', len(data))

# 找 ascii 里含 fmi 的字符串
for m in re.finditer(rb'fmi[a-z0-9\-]*', data):
    s = m.group().decode('latin1')
    print(f'  0x{m.start():05x}: {s}')

# 找 0x32000000 之类的字面量（小端）
for base in (0x32000000, 0x31200000, 0x32100000, 0x32200000, 0x32300000):
    needle = struct.pack('<I', base)
    idx = [m.start() for m in re.finditer(re.escape(needle), data)]
    print(f'  base 0x{base:08x}: {len(idx)} 次 {[hex(i) for i in idx[:6]]}')
