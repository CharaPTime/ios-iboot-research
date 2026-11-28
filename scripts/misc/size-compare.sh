#!/bin/bash
# 统计我们编出来的 LLB 对象的代码/数据体积，与真机 img3 的 DATA 长度对比
cd "$HOME/iboot" || exit 1
python3 - <<'PY'
import glob, os, subprocess, collections

def sect_sizes(path):
    out = subprocess.run(['arm-none-eabi-readelf', '-S', '-W', path], capture_output=True, text=True).stdout
    tot = collections.Counter()
    for line in out.splitlines():
        f = line.split()
        if len(f) >= 7 and f[1].startswith('.'):
            try:
                tot[f[1]] += int(f[5], 16)
            except ValueError:
                pass
    return tot

agg = collections.Counter()
n = 0
for o in glob.glob(os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG/**/*.o'), recursive=True):
    n += 1
    for k, v in sect_sizes(o).items():
        agg[k] += v
print(f'objects: {n}')
for k in ('.text', '.rodata', '.data', '.bss'):
    print(f'  {k:8s} 0x{agg[k]:06x}  {agg[k]:7d} bytes')

# 真机 img3 的 DATA 长度
real = {'LLB': 0x25000, 'iBoot': 0x48000, 'iBSS': 0x14000, 'iBEC': 0x48000}
print('\nreal 9.0 iPad2 img3 DATA sizes:')
for k, v in real.items():
    print(f'  {k:5s} 0x{v:x}  {v:7d} bytes')
PY
