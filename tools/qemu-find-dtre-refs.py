#!/usr/bin/env python3
"""在 4.3 的 iBoot 里找 'dtre' / 'logo' 这类镜像类型常量的引用点（movw/movt 或字面量池）"""
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()

def find_u32(v):
    hits, start = [], 0
    needle = struct.pack('<I', v)
    while True:
        i = img.find(needle, start)
        if i < 0:
            break
        hits.append(BASE + i)
        start = i + 1
    return hits

def find_u16_pair(v):
    """movw 会用到低 16 位立即数"""
    lo = v & 0xffff
    hits, start = [], 0
    needle = struct.pack('<H', lo)
    while True:
        i = img.find(needle, start)
        if i < 0:
            break
        hits.append(BASE + i)
        start = i + 1
    return hits

for name in ('dtre', 'logo', 'ibot', 'chg0'):
    v_le = struct.unpack('<I', name.encode())[0]
    u32 = find_u32(v_le)
    print(f'{name!r}: LE=0x{v_le:08x}  完整字面量出现 {len(u32)} 次: {[hex(x) for x in u32[:6]]}')

print()
print('== .rodata 里所有 4 字符 tag ==')
i = 0x2f000
seen = set()
while i < len(img) - 4:
    s = img[i:i + 4]
    if all(0x61 <= c <= 0x7a for c in s) and s not in seen:
        seen.add(s)
        print(f'  0x{BASE+i:x}: {s.decode()}')
    i += 1
