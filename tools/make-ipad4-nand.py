#!/usr/bin/env python3
"""
生成 iPad 4（A6X / PPN）的假 NAND 前几页：
  - 真实几何：page=16384, spare=64, pages_per_block=128, blocks_per_ce=4176, ce=2
  - 每片第 0、1 页放 Un1box 的 A6 工厂头（1536 字节，XOR 0xFF）
"""
import struct, json

PAGE = 16384
SPARE = 64
PAGES_PER_BLOCK = 128
BLOCKS_PER_CE = 4176
RECORD = PAGE + SPARE

# ---- 工厂头（与 make-a6-nand.py 相同） ----
BLOCKS = BLOCKS_PER_CE

def put(b, at, v, n):
    for i in range(n):
        b[at+i] = (v >> (8*i)) & 0xFF

def tag(b, s, at):
    raw = s.encode()[:4].ljust(4, b'\0')
    b[at:at+4] = raw

def checksum(b, start, size):
    a = c = 255
    for i in range(size):
        a = (a + b[start+i]) & 0xFFFFFFFF
        c = (c + a) & 0xFFFFFFFF
        if (i+1) % 21 == 0:
            a = (a & 255) + (a >> 8)
            c = (c & 255) + (c >> 8)
    for _ in range(2):
        a = (a & 255) + (a >> 8)
        c = (c & 255) + (c >> 8)
    b[start+size] = a & 0xFF
    b[start+size+1] = c & 0xFF

def factory_header():
    b = bytearray(1536)
    tag(b, "ndrG", 0)
    put(b, 8, 1, 4)
    put(b, 12, 9, 4)
    for i, v in enumerate([1, 2, BLOCKS_PER_CE, PAGES_PER_BLOCK, PAGE//512, SPARE, 6, 0xDEADCAFE]):
        put(b, 0x200 + 4*i, v, 4)
    put(b, 0x224, 0xDEADCAFE, 4)
    checksum(b, 0x224, 42)
    parts = [("boot",0,1,2), ("plog",4,1,0x108), ("nvrm",2,3,0x108), ("firm",2,1,0x308),
             ("fsys",1,BLOCKS_PER_CE-1,6), ("scfg",0,1,1), ("diag",0,1,1), ("fbbt",0,1,1)]
    for i in range(32):
        name, a, c, dd = parts[i] if i < len(parts) else ("none",0,0,0)
        at = 0x400 + 16*i
        tag(b, name[::-1], at)
        put(b, at+4, a, 4); put(b, at+8, c, 4); put(b, at+12, dd, 4)
    tag(b, "rAps", 0x250); put(b, 0x254, 12, 2)
    tag(b, "sbus", 0x35C); put(b, 0x360, 12, 2); put(b, 0x362, 2, 1)
    for i in range(12):
        put(b, 0x25A + 4*i, 1 + i//2, 3)
        put(b, 0x25D + 4*i, i % 2, 1)
        put(b, 0x366 + i, i+2, 1)
    checksum(b, 0x250, 0x10A)
    checksum(b, 0x35C, 0x4A)
    return bytes(b)

def main():
    hdr = factory_header()
    rec = bytearray(RECORD)
    for i, v in enumerate(hdr):
        rec[i] = v ^ 0xFF
    rec = bytes(rec)

    # 只生成前 4 个块（4*128=512 页，足够 iBoot 早期读取）
    nblocks = 4
    img = bytearray(nblocks * PAGES_PER_BLOCK * RECORD)
    for blk in range(nblocks):
        for pg in range(PAGES_PER_BLOCK):
            off = (blk*PAGES_PER_BLOCK + pg) * RECORD
            img[off:off+RECORD] = rec if (blk == 0 and pg < 2) else b'\xff' * RECORD
    open('/tmp/ipad4_nand.img', 'wb').write(img)
    print('镜像:', len(img), 'bytes =', len(img)//1024, 'KiB')
    print('块 0 的第 0/1 页 = 工厂头（XOR 0xFF），其余页 = 0xFF')

    # 解一下 device-readid
    v = 5519054884944
    print('\ndevice-readid =', v, '= 0x%x' % v, '-> bytes', v.to_bytes(8, 'big').hex(' '))
    print('manufacturer-id  = 98 00 01 26 15 02 00 00   (0x98 = Toshiba)')

if __name__ == '__main__':
    main()
