#!/usr/bin/env python3
""""Ghidra-lite" v2：capstone + detail 已开启，统计 bl 目标与字符串 xref"""
import struct
from collections import Counter
from capstone import Cs, CS_ARCH_ARM, CS_MODE_THUMB

IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

md = Cs(CS_ARCH_ARM, CS_MODE_THUMB)
md.detail = True

calls = Counter()
for off in range(0, len(data) - 4, 2):
    for ins in md.disasm(data[off:off + 4], BASE + off):
        if ins.mnemonic in ('bl', 'blx') and ins.operands:
            op = ins.operands[0]
            if op.type == 2:  # ARM_OP_IMM
                tgt = op.imm
                if BASE <= tgt < BASE + len(data):
                    calls[tgt] += 1
        break

print(f'== bl 目标 {len(calls)} 个，Top 25：')
for addr, n in calls.most_common(25):
    print(f'  0x{addr:08x}  被调用 {n} 次')

print('\n== 关键字符串 xref ==')
for k in ('boot-device', 'boot-partition', 'ramdisk', 'nand0', 'krnl',
          '/boot/System/Library', 'nand', 'blockdev', 'bdev'):
    idx = data.find(k.encode())
    if idx < 0:
        print(f'  {k!r}: 未找到'); continue
    va = BASE + idx
    needle = struct.pack('<I', va)
    refs, start = [], 0
    while True:
        i = data.find(needle, start)
        if i < 0:
            break
        refs.append(BASE + i); start = i + 1
    print(f'  {k!r} @0x{va:08x}: {len(refs)} 处 {[hex(r) for r in refs[:6]]}')
