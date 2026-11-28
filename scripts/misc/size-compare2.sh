#!/bin/bash
# 用 objdump -h 解析节大小（readelf 的 "[ 2]" 列名会破坏 split），
# 统计我们编出来的 LLB 代码体积，与真机 img3 的 DATA 长度对比。
cd "$HOME/iboot" || exit 1
python3 - <<'PY'
import glob, os, re, subprocess, collections

sec_re = re.compile(r'^\s*\d+\s+(\.\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)')

def sizes(paths):
    agg = collections.Counter()
    for p in paths:
        out = subprocess.run(['arm-none-eabi-objdump', '-h', p], capture_output=True, text=True).stdout
        for line in out.splitlines():
            m = sec_re.match(line)
            if m:
                agg[m.group(1).split('.')[0] + '.' + m.group(1).split('.')[1] if m.group(1).count('.') > 1 else m.group(1)] += int(m.group(3), 16)
    return agg

objs = glob.glob(os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG/**/*.o'), recursive=True)
libs = [p for p in glob.glob(os.path.expanduser('~/iboot/build-fw/build/lib-*/**/*.a'), recursive=True)]
local = [p for p in glob.glob(os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG/**/*.a'), recursive=True)]

o = sizes(objs)
l = sizes(libs + local)
print(f'app objects: {len(objs)}   static libs: {len(libs)+len(local)}')
for key in ('.text', '.rodata'):
    print(f'  {key:8s} app=0x{o[key]:6x} ({o[key]:7d})   libs=0x{l[key]:6x} ({l[key]:7d})   sum={o[key]+l[key]:7d}')
print(f'  .data    app=0x{o[".data"]:6x}   libs=0x{l[".data"]:6x}')
print(f'  .bss     app=0x{o[".bss"]:6x}   libs=0x{l[".bss"]:6x}')

print('\nreal iPad2 9.0 img3 DATA sizes (encrypted payload length):')
for k, v in (('LLB', 0x25000), ('iBoot', 0x48000), ('iBSS', 0x14000), ('iBEC', 0x48000)):
    print(f'  {k:5s} 0x{v:x} ({v})')
print('\nnote: our "app+libs .text+.rodata" is the *code* that would land in __TEXT;')
print('      the real payload additionally contains Mach-O header, __DATA, padding,')
print('      and Apple\'s linker may dead-strip a lot (GLOBAL_LDFLAGS has -dead_strip).')
PY
