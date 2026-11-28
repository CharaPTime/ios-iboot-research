#!/usr/bin/env python3
"""调试：对比 boot_set_stage 在源码对象与镜像同一位置上的形状序列"""
import re, subprocess, sys

OBJDUMP = "arm-none-eabi-objdump"
insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}([a-z][a-z0-9\.]*)\s*(.*)$")
sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')
from importlib.machinery import SourceFileLoader
sm = SourceFileLoader('sm', '/mnt/e/iOS/iboot-build/shape-match3.py').load_module()

obj = '/home/dev/iboot/build-rel/build/ipad2-LLB-RELEASE/apps/iBoot/boot.o'
binp = '/home/dev/ipsw/dec/LLB.k93.9.0.bin'

# 源码侧
out = subprocess.run([OBJDUMP, '-d', obj], capture_output=True, text=True).stdout
cur = None
src = []
for line in out.splitlines():
    m = re.match(r'^([0-9a-f]+) <([^>]+)>:$', line.strip())
    if m:
        cur = m.group(2); continue
    if cur in ('boot_set_stage', '_boot_set_stage'):
        mi = insn_re.match(line)
        if mi:
            src.append((mi.group(3) + ' ' + mi.group(4).strip(), sm.shape(mi.group(3), mi.group(4))))

# 目标侧
t = sm.target(binp, 'thumb', 0)
tsh, tmn, taddr = sm.target(binp, 'thumb', 0)
start = 0x908
i0 = taddr.index(start)
print('== source boot_set_stage ==')
for mn, sh in src:
    print(f'  {mn:34s} -> {sh}')
print()
print('== target at 0x%x ==' % start)
for k in range(len(src)):
    j = i0 + k
    print(f'  0x{taddr[j]:x}: {tmn[j]:20s} -> {tsh[j]}')
print()
same = sum(1 for k, (_, sh) in enumerate(src) if sh == tsh[i0 + k])
print(f'shape agreement at that offset: {same}/{len(src)}')
