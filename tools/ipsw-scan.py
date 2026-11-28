#!/usr/bin/env python3
"""
ipsw-scan: 从 IPSW 里取出 LLB/iBoot 的 img3，解析标签，判断是否加密，
若未加密则解出 payload（Mach-O）并检查可用的匹配线索。
用法: ipsw-scan.py <ipsw> [outdir]
"""
import os, struct, sys, zipfile

ipsw = sys.argv[1]
outdir = sys.argv[2] or os.path.expanduser('~/ipsw/x')
os.makedirs(outdir, exist_ok=True)

zf = zipfile.ZipFile(ipsw)
names = zf.namelist()
flash = [n for n in names if n.startswith('Firmware/all_flash') and n.endswith('.img3')]
print('all_flash img3 count:', len(flash))
for n in sorted(flash):
    if any(k in n for k in ('iBoot', 'LLB', 'DeviceTree', 'applelogo', 'iBSS', 'iBEC')):
        print('  ', n)

TAGS = {'TYPE', 'DATA', 'VERS', 'SEPO', 'SDOM', 'PROD', 'CHIP', 'BORD', 'CEPO', 'ECID',
        'KBAG', 'SHSH', 'CERT', 'RAND', 'BATT', 'NONC', 'CPID', 'BCFG', 'CPRV', 'CPFM'}


def parse_img3(blob, name):
    magic = blob[0:4]
    print(f'\n== {os.path.basename(name)} == magic={magic!r} size={len(blob)}')
    if magic != b'3gmI':
        print('  not an img3'); return None
    full = struct.unpack('<I', blob[4:8])[0]
    ident = blob[16:20][::-1].decode('latin1')
    print(f'  fullSize={full} ident={ident!r}')
    off, tags = 0x14, {}
    while off + 12 <= min(full, len(blob)):
        tag = blob[off:off + 4][::-1].decode('latin1')
        tlen = struct.unpack('<I', blob[off + 4:off + 8])[0]
        dlen = struct.unpack('<I', blob[off + 8:off + 12])[0]
        if tag not in TAGS:
            print(f'  [stop] unknown tag {tag!r} at 0x{off:x}'); break
        tags.setdefault(tag, []).append((off, tlen, dlen))
        if tlen == 0:
            print(f'  {tag}: len=0 (end)'); break
        off += tlen
    for t, lst in tags.items():
        for o, tl, dl in lst:
            extra = ''
            if t == 'DATA':
                first = blob[o + 12:o + 12 + 8]
                extra = f' data[:8]={first!r}'
            if t == 'KBAG':
                kb = blob[o + 12:o + 12 + dlen]
                if len(kb) >= 12:
                    iv = kb[0:16]; key = kb[16:32]
                    sel = struct.unpack('<I', kb[32:36])[0] if len(kb) >= 36 else -1
                    extra = f' iv={iv.hex()} key_enc={key.hex()} selector={sel}'
            print(f'  {t}: off=0x{o:x} taglen=0x{tl:x} datalen=0x{dl:x}{extra}')
    print('  ENCRYPTED (KBAG present)' if 'KBAG' in tags else '  NOT ENCRYPTED (no KBAG)')
    return tags, blob


for n in sorted(flash):
    if not any(k in n for k in ('iBoot', 'LLB')):
        continue
    blob = zf.read(n)
    open(os.path.join(outdir, os.path.basename(n)), 'wb').write(blob)
    res = parse_img3(blob, n)
    if not res:
        continue
    tags, blob = res
    if 'KBAG' in tags:
        print('  -> payload is AES-encrypted; need the GID key to decrypt')
        continue
    d = tags['DATA'][0]
    payload = blob[d[0] + 12: d[0] + 12 + d[2]]
    out = os.path.join(outdir, os.path.basename(n) + '.payload')
    open(out, 'wb').write(payload)
    magic = struct.unpack('>I', payload[:4])[0]
    print(f'  payload -> {out} ({len(payload)} bytes, magic 0x{magic:08x})')
    print('  looks like Mach-O armv7' if magic in (0xfeedface,) else '  (not a plain Mach-O header)')
