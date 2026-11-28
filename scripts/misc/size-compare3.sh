#!/bin/bash
cd "$HOME/iboot" || exit 1
python3 - <<'PY'
import glob, os, re, subprocess

sec_re = re.compile(r'^\s*\d+\s+(\.\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)')

def sizes(paths):
    t = r = d = b = 0
    for p in paths:
        out = subprocess.run(['arm-none-eabi-objdump', '-h', p], capture_output=True, text=True).stdout
        for line in out.splitlines():
            m = sec_re.match(line)
            if not m:
                continue
            name, size = m.group(1), int(m.group(2), 16)
            if name.startswith('.text'):   t += size
            elif name.startswith('.rodata'): r += size
            elif name.startswith('.data'):  d += size
            elif name.startswith('.bss'):   b += size
    return t, r, d, b

objs = glob.glob(os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG/**/*.o'), recursive=True)
libs = glob.glob(os.path.expanduser('~/iboot/build-fw/build/lib-*/**/*.a'), recursive=True) + \
       glob.glob(os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG/**/*.a'), recursive=True)
at, ar, _, _ = sizes(objs)
lt, lr, _, _ = sizes(libs)
print(f'app objects {len(objs)}: text+rodata = {at+ar} bytes (0x{at+ar:x})')
print(f'static libs {len(libs)}: text+rodata = {lt+lr} bytes (0x{lt+lr:x})')
print(f'TOTAL code+rodata        = {at+ar+lt+lr} bytes (0x{at+ar+lt+lr:x})')
print()
print('real 9.0 iPad2 img3 DATA (encrypted): LLB=151552 (0x25000)  iBoot/iBEC=294912 (0x48000)  iBSS=81920 (0x14000)')
PY
