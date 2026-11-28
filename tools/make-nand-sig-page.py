#!/usr/bin/env python3
"""
按 Un1box k48nand.rs 的 special_page() 生成 NAND 特殊页。
布局（Rust 原版）：
    page[0..magic.len()] = magic
    put32(page, 16, hdr_ver)
    for i in 0..8: put32(page, 20+4*i, cands[i] 或 0xFFFFFFFF)
    put32(page, 0x34, payload.len())
    page[0x38..] = payload
    spare(12) = 0xA5 * 10, 0, 0
"""
import struct, sys

META = 12

def special_page(page_size, magic, hdr_ver=0, cands=(), payload=b"", spare=None):
    page = bytearray(page_size)
    page[0:len(magic)] = magic.encode()
    struct.pack_into('<I', page, 16, hdr_ver)
    for i in range(8):
        v = cands[i] if i < len(cands) and cands[i] is not None else 0xFFFFFFFF
        struct.pack_into('<I', page, 20 + 4 * i, v)
    struct.pack_into('<I', page, 0x34, len(payload))
    page[0x38:0x38 + len(payload)] = payload
    meta = bytearray(spare if spare else [0xA5] * META)
    meta[10] = 0
    meta[11] = 0
    return bytes(page), bytes(meta)

def nand_signature(epoch=1, flags=0x4, page_size=4096, cand=(0,)):
    nsig = 0x43313130 + epoch
    payload = struct.pack('<II', nsig, flags)
    return special_page(page_size, "NANDDRIVERSIGN", 0, cand, payload)

if __name__ == '__main__':
    page, meta = nand_signature()
    print('page_size =', len(page), ' spare =', len(meta))
    print('page[0:32]   =', page[:32])
    print('  magic      =', page[:14])
    print('  hdr_ver    =', struct.unpack_from('<I', page, 16)[0])
    print('  cand[0]    = 0x%08x' % struct.unpack_from('<I', page, 20)[0])
    print('  payloadlen =', struct.unpack_from('<I', page, 0x34)[0])
    n, f = struct.unpack_from('<II', page, 0x38)
    print('  nSig       = 0x%08x  (%s + %d)' % (n, bytes([n & 0xff, (n>>8)&0xff, (n>>16)&0xff]).decode('latin1'), n - 0x43313130))
    print('  flags      = 0x%08x' % f)
    print('spare        =', meta.hex())
    open('/tmp/nand_driversign_page.bin', 'wb').write(page + meta)
    print('写入 /tmp/nand_driversign_page.bin')
