#!/usr/bin/env python3
"""iPad3,4 6.1.3 全部 img3 的元数据：ident、VERS、SEPO/CHIP/BORD、KBAG 有无、payload 大小"""
import os, struct, zipfile

IPSW = os.path.expanduser('~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw')

def tags_of(blob):
    if blob[0:4] != b'3gmI':
        return None, {}
    ident = blob[16:20][::-1].decode('latin1', 'replace')
    out, off = {}, 20
    while off + 12 <= len(blob):
        tag = blob[off:off + 4][::-1].decode('latin1', 'replace')
        skip, blen = struct.unpack('<II', blob[off + 4:off + 12])
        if skip < 12:
            break
        out.setdefault(tag, (off, skip, blen))
        if skip == 12:
            break
        off += skip
    return ident, out

def val32(blob, tags, name):
    if name not in tags:
        return None
    off = tags[name][0]
    return struct.unpack('<I', blob[off + 12: off + 16])[0]

zf = zipfile.ZipFile(IPSW)
rows = []
for n in sorted(zf.namelist()):
    if not n.endswith('.img3'):
        continue
    blob = zf.read(n)
    ident, tags = tags_of(blob)
    if ident is None:
        rows.append((os.path.basename(n), 'NOT-IMG3', '', '', '', '', len(blob)))
        continue
    vers = ''
    if 'VERS' in tags:
        off, skip, blen = tags['VERS']
        raw = blob[off + 12: off + 12 + blen]
        vers = raw.split(b'\0')[0].decode('latin1', 'replace')
        if '<string>' in vers:
            vers = vers.split('<string>')[-1].split('<')[0]
    sepo, chip, bord = val32(blob, tags, 'SEPO'), val32(blob, tags, 'CHIP'), val32(blob, tags, 'BORD')
    enc = 'KBAG' if 'KBAG' in tags else '明文'
    plen = tags['DATA'][2] if 'DATA' in tags else 0
    rows.append((os.path.basename(n), ident,
                 f'{sepo:#x}' if sepo is not None else '',
                 f'{chip:#x}' if chip is not None else '',
                 f'{bord:#x}' if bord is not None else '',
                 f'{enc}', plen, vers))

print(f'{"image":46s} {"ident":6s} {"SEPO":6s} {"CHIP":8s} {"BORD":6s} {"加密":5s} {"payload":>9s}  VERS')
for r in rows:
    if len(r) == 7:
        print(f'{r[0]:46s} {r[1]:6s} {"":6s} {"":8s} {"":6s} {"":5s} {r[6]:>9d}')
    else:
        print(f'{r[0]:46s} {r[1]:6s} {r[2]:6s} {r[3]:8s} {r[4]:6s} {r[5]:5s} {r[6]:>9d}  {r[7]}')
