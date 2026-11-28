#!/usr/bin/env python3
"""CP15 IMPDEF NOP 补丁（修正版：mask 已含 coproc=p15，不再额外判断 bit24-27）"""
import struct, sys

def patch(src, dst):
    d = bytearray(open(src, 'rb').read())
    hits = []
    for off in range(0, len(d) - 4, 4):
        w = struct.unpack_from('<I', d, off)[0]
        if (w & 0x0FF00F00) in (0x0E200F00, 0x0E300F00):
            hits.append((off, w))
            struct.pack_into('<I', d, off, 0xE1A00000)
    open(dst, 'wb').write(d)
    return hits

if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    hits = patch(src, dst)
    print(f'patched {len(hits)} instructions:')
    for off, w in hits[:15]:
        print(f'  file 0x{off:05x}  was 0x{w:08x}')
