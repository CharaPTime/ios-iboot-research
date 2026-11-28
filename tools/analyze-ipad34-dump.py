#!/usr/bin/env python3
"""分析 iPad 4 逻辑磁盘前 64 MiB"""
import struct, sys

P = '/mnt/e/iOS/iboot-build/ipad34-dump/first64m.img'
d = open(P, 'rb').read()
print('size =', len(d), 'bytes =', len(d)//1024//1024, 'MiB')

print('\n== 前 64 字节 ==')
print(d[:64].hex(' '))

print('\n== MBR 分区表（偏移 446 起 4 项）==')
for i in range(4):
    off = 446 + 16*i
    e = d[off:off+16]
    if len(e) < 16:
        break
    boot, ptype = e[0], e[4]
    lba = struct.unpack_from('<I', e, 8)[0]
    cnt = struct.unpack_from('<I', e, 12)[0]
    print(f'  [{i}] type=0x{ptype:02x} start_lba={lba} ({lba*512/1024/1024:.2f} MiB) sectors={cnt} ({cnt*512/1024/1024:.2f} MiB)')

print('\n== 结尾魔数 ==')
print('  0x1FE =', d[0x1FE:0x200].hex(' '))

print('\n== 搜索一些关键词 ==')
for kw in (b'ndrG', b'C11', b'syscfg', b'NAND', b'PPN', b'BTOC', b'VSVFL', b'WMR_'):
    idx = d.find(kw)
    print(f'  {kw!r}: {"0x%x" % idx if idx >= 0 else "未找到"}')
