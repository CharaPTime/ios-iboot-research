#!/usr/bin/env python3
"""
分析刚下载的 iPad3,4 6.1.3 (10B329) IPSW：
  - 校验 SHA-1
  - 列出 all_flash 里的镜像
  - 解析 iBoot 的 IMG3 头/标签（KBAG、SEPO、BORD、CHIP、类型/ident）
  - 报告 payload 大小（用于后续解密与加载地址推断）
"""
import hashlib, json, os, struct, sys, zipfile

IPSW = os.path.expanduser('~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw')
EXPECT_SHA1 = 'e4de25259eff8deb00859c0482e57c02630b3103'

def sha1_of(path, chunk=1 << 20):
    h = hashlib.sha1()
    with open(path, 'rb') as f:
        while True:
            b = f.read(chunk)
            if not b:
                break
            h.update(b)
    return h.hexdigest()

def parse_img3(blob):
    if blob[0:4] != b'3gmI':
        return None
    ident = blob[16:20][::-1].decode('latin1', 'replace')
    size = struct.unpack('<I', blob[4:8])[0]
    tags, off = {}, 20
    while off + 12 <= len(blob):
        tag = blob[off:off + 4][::-1].decode('latin1', 'replace')
        skip, blen = struct.unpack('<II', blob[off + 4:off + 12])
        if skip < 12:
            break
        tags.setdefault(tag, (off, skip, blen))
        if skip == 12:
            break
        off += skip
    return {'ident': ident, 'size': size, 'tags': tags, 'raw': blob}

def main():
    print('file:', IPSW, os.path.getsize(IPSW), 'bytes')
    got = sha1_of(IPSW)
    print('sha1:', got, 'OK' if got == EXPECT_SHA1 else f'MISMATCH (expect {EXPECT_SHA1})')
    print()

    zf = zipfile.ZipFile(IPSW)
    names = [n for n in zf.namelist() if 'all_flash' in n or n.lower().endswith('.img3')]
    print('== all_flash 镜像 ==')
    for n in sorted(names):
        print(f'  {zf.getinfo(n).file_size:>9d}  {n}')
    print()

    # iBoot
    target = None
    for n in zf.namelist():
        if os.path.basename(n).lower().startswith('iboot') and n.endswith('.img3'):
            target = n
            break
    print('== iBoot 解析:', target)
    if target:
        blob = zf.read(target)
        info = parse_img3(blob)
        if not info:
            print('  不是 IMG3！')
            return
        print(f'  ident={info["ident"]}  img3_size={info["size"]}  file_size={len(blob)}')
        for tag, (off, skip, blen) in info['tags'].items():
            print(f'  tag {tag}: off=0x{off:x} skip=0x{skip:x} len=0x{blen:x} ({blen})')
        # KBAG 细节
        if 'KBAG' in info['tags']:
            off = info['tags']['KBAG'][0]
            kb = blob[off + 12: off + 12 + 56]
            sel, keysize = struct.unpack('<II', kb[0:8])
            print(f'  KBAG: selector={sel} (1=ChipUnique/2=ChipUniqueDev) key_size={keysize} bits')
            print(f'        iv  = {kb[8:24].hex()}')
            print(f'        key = {kb[24:56].hex()}  (GID-wrapped，解密需要设备 UID 或公开密钥)')
        if 'DATA' in info['tags']:
            off, skip, blen = info['tags']['DATA']
            payload = blob[off + 12: off + 12 + blen]
            print(f'  DATA payload: {len(payload)} 字节, 前 16B = {payload[:16].hex()}')
        print(f'  加密: {"是（有 KBAG）" if "KBAG" in info["tags"] else "否"}')

if __name__ == '__main__':
    main()
