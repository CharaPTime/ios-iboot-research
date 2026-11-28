#!/usr/bin/env python3
"""
A6 家族（iPhone 5 / iPad 4 A6X 同族）NAND 工厂头生成器。
逐行移植 Un1box crates/lighttouch-firmware/src/a6nand.rs 的 factory_header()。

  页大小 16384、spare 64、每块 256 页、每 CE 2128 块
  头长 1536 字节，写在每个 chip 的第 0 页（同一个 record 写两次）
  存储时整条 record XOR 0xFF
"""
import struct

PAGE_BYTES = 16_384
SPARE_BYTES = 64
PAGES_PER_BLOCK = 256
BLOCKS_PER_CE = 2128
RECORD_BYTES = PAGE_BYTES + SPARE_BYTES


def put(b, at, value, count):
    for i in range(count):
        b[at + i] = (value >> (8 * i)) & 0xFF


def tag(b, value, at):
    raw = value.encode()[:4]
    raw = raw + b"\x00" * (4 - len(raw))
    b[at:at + 4] = raw


def checksum(b, start, size):
    a, c = 255, 255
    for i in range(size):
        a = (a + b[start + i]) & 0xFFFFFFFF
        c = (c + a) & 0xFFFFFFFF
        if (i + 1) % 21 == 0:
            a = (a & 255) + (a >> 8)
            c = (c & 255) + (c >> 8)
    for _ in range(2):
        a = (a & 255) + (a >> 8)
        c = (c & 255) + (c >> 8)
    b[start + size] = a & 0xFF
    b[start + size + 1] = c & 0xFF


def factory_header():
    b = bytearray(1536)
    tag(b, "ndrG", 0)
    put(b, 8, 1, 4)
    put(b, 12, 9, 4)

    fields = [1, 2, BLOCKS_PER_CE, PAGES_PER_BLOCK,
              PAGE_BYTES // 512, SPARE_BYTES, 6, 0xDEADCAFE]
    for i, v in enumerate(fields):
        put(b, 0x200 + 4 * i, v, 4)
    put(b, 0x224, 0xDEADCAFE, 4)
    checksum(b, 0x224, 42)

    parts = [
        ("boot", 0, 1, 2),
        ("plog", 4, 1, 0x108),
        ("nvrm", 2, 3, 0x108),
        ("firm", 2, 1, 0x308),
        ("fsys", 1, BLOCKS_PER_CE - 1, 6),
        ("scfg", 0, 1, 1),
        ("diag", 0, 1, 1),
        ("fbbt", 0, 1, 1),
    ]
    for i in range(32):
        name, a, c, d = parts[i] if i < len(parts) else ("none", 0, 0, 0)
        at = 0x400 + 16 * i
        tag(b, name[::-1], at)          # Rust: name.chars().rev()
        put(b, at + 4, a, 4)
        put(b, at + 8, c, 4)
        put(b, at + 12, d, 4)

    tag(b, "rAps", 0x250)
    put(b, 0x254, 12, 2)
    tag(b, "sbus", 0x35C)
    put(b, 0x360, 12, 2)
    put(b, 0x362, 2, 1)
    for i in range(12):
        put(b, 0x25A + 4 * i, 1 + i // 2, 3)
        put(b, 0x25D + 4 * i, i % 2, 1)
        put(b, 0x366 + i, i + 2, 1)
    checksum(b, 0x250, 0x10A)
    checksum(b, 0x35C, 0x4A)
    return bytes(b)


def build_chip_prefix():
    """返回写在一个 chip 起始处的两个 record（XOR 0xFF）"""
    h = factory_header()
    record = bytearray(RECORD_BYTES)
    for i, v in enumerate(h):
        record[i] = v ^ 0xFF
    return bytes(record) * 2


if __name__ == "__main__":
    h = factory_header()
    print("header len =", len(h))
    print("magic       =", h[0:4])
    print("part[0]     =", h[0x400:0x410])
    print("rAps        =", h[0x250:0x254], " sbus =", h[0x35C:0x360])
    print("0x200 字段  =", [struct.unpack_from('<I', h, 0x200+4*i)[0] for i in range(8)])
    rec = build_chip_prefix()
    open('/tmp/a6_nand_prefix.bin', 'wb').write(rec)
    print("chip 起始前缀 =", len(rec), "bytes -> /tmp/a6_nand_prefix.bin")
