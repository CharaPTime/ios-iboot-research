#!/bin/bash
# Quick feasibility check for the *string-anchor* symbol recovery method:
# how many distinctive strings does the 4.3 firmware share with our iOS 9 objects?
python3 - <<'PY'
import re, subprocess, os, glob

BIN = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
OBJDIR = os.path.expanduser('~/iboot/build-fw/build/ipad2-LLB-DEBUG')

def strings(blob, minlen=10):
    out = set()
    for m in re.finditer(rb'[\x20-\x7e]{%d,}' % minlen, blob):
        out.add(m.group())
    return out

bin_s = strings(open(BIN, 'rb').read())

def rodata_of(obj):
    # section VMA/size from readelf, then slice the .rodata bytes
    txt = subprocess.run(['arm-none-eabi-readelf', '-S', '-W', obj],
                         capture_output=True, text=True).stdout
    data = open(obj, 'rb').read()
    for line in txt.splitlines():
        f = line.split()
        if len(f) >= 7 and '.rodata' in f[1]:
            off, size = int(f[4], 16), int(f[5], 16)
            return data[off:off + size]
    return b''

src = set()
files = 0
for obj in glob.glob(os.path.join(OBJDIR, '**', '*.o'), recursive=True):
    files += 1
    src |= strings(rodata_of(obj))

common = src & bin_s
print(f'objects scanned: {files}')
print(f'distinct strings >=10 chars: source={len(src)} firmware={len(bin_s)}')
print(f'identical strings shared   : {len(common)}')
print('--- sample 20 shared strings ---')
for s in sorted(common, key=len, reverse=True)[:20]:
    print('  ', s.decode('latin1')[:80])
PY
