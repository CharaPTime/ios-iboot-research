#!/usr/bin/env python3
"""
按 Un1box k48nand.rs 的布局生成一份"更真实"的假 NAND：
  - 每个块 pages_per_block 页，每页 page_size + spare
  - VFL 上下文块：VFL_BLOCKS = [1,2,3,4]（这里用小几何便于放进 8 KiB 区域）
  - NANDDRIVERSIGN 特殊页写在候选块
"""
import struct

PAGE   = 512        # 我们的假 blockdev 以 512 字节为块
SPARE  = 16
PAGES_PER_BLOCK = 16
BLOCK  = PAGE + SPARE
BLOCKS = 16         # 16 块 * 16 页 * 528 = 135 KiB（先给大一点）

def put32(buf, off, v):
    struct.pack_into('<I', buf, off, v)

def special_page(magic, hdr_ver=0, cands=(), payload=b""):
    page = bytearray(PAGE)
    page[0:len(magic)] = magic.encode()
    put32(page, 16, hdr_ver)
    for i in range(8):
        v = cands[i] if i < len(cands) and cands[i] is not None else 0xFFFFFFFF
        put32(page, 20 + 4 * i, v)
    put32(page, 0x34, len(payload)) if 0x34 + 4 <= PAGE else None
    if payload and 0x38 + len(payload) <= PAGE:
        page[0x38:0x38 + len(payload)] = payload
    spare = bytes([0xA5] * 10 + [0, 0])
    return bytes(page) + spare

def build():
    total = BLOCKS * PAGES_PER_BLOCK * BLOCK
    img = bytearray(total)

    def write_page(blk, pg, data):
        off = (blk * PAGES_PER_BLOCK + pg) * BLOCK
        img[off:off + len(data)] = data

    # NANDDRIVERSIGN：epoch=1, flags=0x4，候选块 = 4
    nsig_payload = struct.pack('<II', 0x43313130 + 1, 0x4)
    sig = special_page("NANDDRIVERSIGN", 0, (4,), nsig_payload)
    for pg in range(PAGES_PER_BLOCK):
        write_page(4, pg, sig)

    # BBT 放在块 0（全 0xFF = 全好块）
    for pg in range(PAGES_PER_BLOCK):
        off = (0 * PAGES_PER_BLOCK + pg) * BLOCK
        img[off:off + BLOCK] = b'\xff' * BLOCK

    return bytes(img)

if __name__ == '__main__':
    data = build()
    open('/tmp/fake_nand_real.bin', 'wb').write(data)
    print('size =', len(data), 'bytes =', len(data) // 1024, 'KiB')
    print('NANDDRIVERSIGN 在块 4 的每页；BBT 在块 0（全 0xFF）')
