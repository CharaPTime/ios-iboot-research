#!/usr/bin/env python3
"""
"Ghidra-lite"：用 capstone 对 iPad 2 的 iBoot 做一次粗粒度自动分析
  - 以 2 字节步进尝试 Thumb 解码，收集 bl 目标（函数候选）与调用次数
  - 找关键字符串的字面量引用（xref）
  - 输出最"热门"的函数，便于下一步定位 lookup_blockdev / strcmp / env_*
"""
import struct
from collections import Counter, defaultdict
from capstone import Cs, CS_ARCH_ARM, CS_MODE_THUMB, CS_MODE_ARM

IMG = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE = 0x9FF00000
data = open(IMG, 'rb').read()

md_t = Cs(CS_ARCH_ARM, CS_MODE_THUMB)
md_t.detail = False

# ---------- 1. 收集 bl 目标 ----------
calls = Counter()
for off in range(0, len(data) - 4, 2):
    for ins in md_t.disasm(data[off:off + 4], BASE + off):
        if ins.mnemonic in ('bl', 'blx') and ins.operands:
            tgt = ins.operands[0].imm
            if BASE <= tgt < BASE + len(data):
                calls[tgt] += 1
        break

print(f'== bl 目标（函数候选）共 {len(calls)} 个，Top 25：')
for addr, n in calls.most_common(25):
    print(f'  0x{addr:08x}  被调用 {n} 次')

# ---------- 2. 关键字符串 xref ----------
def cstr_at(off, n=64):
    end = data.find(b'\0', off)
    return data[off:end][:n].decode('latin1', 'replace')

keys = ['boot-device', 'ramdisk', 'boot-partition', 'nand0', 'krnl',
        '/boot/System/Library', 'bdev', 'blockdev']
print('\n== 关键字符串与引用 ==')
for k in keys:
    idx = data.find(k.encode())
    if idx < 0:
        print(f'  {k!r}: 未找到')
        continue
    va = BASE + idx
    needle = struct.pack('<I', va)
    refs, start = [], 0
    while True:
        i = data.find(needle, start)
        if i < 0:
            break
        refs.append(BASE + i)
        start = i + 1
    print(f'  {k!r} @0x{va:08x}: {len(refs)} 处 xref {[hex(r) for r in refs[:6]]}')
