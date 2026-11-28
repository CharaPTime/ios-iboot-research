#!/bin/bash
# 用刚拿到的 key 解密 iPad3,4 6.1.3 的 iBoot / LLB / DeviceTree
set -e
IN="$HOME/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw"
OUT="$HOME/ipsw/ipad4"
mkdir -p "$OUT"

python3 - "$IN" "$OUT" <<'PY'
import json, os, struct, subprocess, sys, zipfile, hashlib

ipsw, outdir = sys.argv[1], sys.argv[2]
keys = json.load(open('/mnt/e/iOS/iboot-build/ipad34-keys.json'))['values']

targets = {
    'iBoot':      ('Firmware/all_flash/all_flash.p101ap.production/iBoot.p101ap.RELEASE.img3',
                   'iBootIV', 'iBootKey'),
    'LLB':        ('Firmware/all_flash/all_flash.p101ap.production/LLB.p101ap.RELEASE.img3',
                   'LLBIV', 'LLBKey'),
    'DeviceTree': ('Firmware/all_flash/all_flash.p101ap.production/DeviceTree.p101ap.img3',
                   'DeviceTreeIV', 'DeviceTreeKey'),
}

def tags_of(blob):
    out, off = {}, 20
    while off + 12 <= len(blob):
        tag = blob[off:off+4][::-1].decode('latin1','replace')
        skip, blen = struct.unpack('<II', blob[off+4:off+12])
        if skip < 12:
            break
        out.setdefault(tag, (off, skip, blen))
        if skip == 12:
            break
        off += skip
    return out

zf = zipfile.ZipFile(ipsw)
for name, (path, ivk, keyk) in targets.items():
    blob = zf.read(path)
    tags = tags_of(blob)
    off, skip, blen = tags['DATA']
    data = blob[off+12: off+12+blen]
    aligned = len(data) & ~0xf
    tmp = os.path.join(outdir, f'{name}.enc')
    open(tmp, 'wb').write(data[:aligned])
    dst = os.path.join(outdir, f'{name}.bin')
    r = subprocess.run(['openssl','enc','-d','-aes-256-cbc','-nopad',
                        '-K', keys[keyk], '-iv', keys[ivk], '-in', tmp, '-out', dst],
                       capture_output=True, text=True)
    if r.returncode != 0:
        print(f'{name}: openssl 失败: {r.stderr.strip()}')
        continue
    if data[aligned:]:
        with open(dst, 'ab') as f:
            f.write(data[aligned:])
    d = open(dst, 'rb').read()
    print(f'{name:11s} {len(d):>8d} bytes  magic={d[:4].hex()}  sha256={hashlib.sha256(d).hexdigest()[:16]}')
PY

echo
ls -l "$OUT"
echo
echo "== iBoot 前 32 字节 =="
xxd -l 32 "$OUT/iBoot.bin" 2>/dev/null || od -A x -t x1z -v "$OUT/iBoot.bin" | head -2
