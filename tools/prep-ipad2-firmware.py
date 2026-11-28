#!/usr/bin/env python3
"""
prep-ipad2-firmware.py —— 按 ipad2-catalog.json 把 IPSW 里需要的镜像解密出来，
摆成一份"固件目录"（对应 Un1box 里 FirmwareKit 的角色）。

输出:
  <out>/<image>.payload     解密后的裸数据（img3 的 DATA 段）
  <out>/manifest.json       每个镜像的类型/地址/大小/SHA-256
  <out>/nand/               （占位）将来给假 NAND 用，先按镜像类型命名
"""
import csv, hashlib, json, os, struct, subprocess, sys, zipfile

CATALOG = '/mnt/e/iOS/iboot-build/ipad2-catalog.json'
IPSW = os.path.expanduser('~/ipsw/iPad2,1_9.0_13A344_Restore.ipsw')
OUT = os.path.expanduser('~/ipsw/firmware/k93ap')
BASE_HINT = 0x9FF00000


def parse_img3(blob):
    if blob[0:4] != b'3gmI':
        return None, None
    off, tags = 20, {}
    while off + 12 <= len(blob):
        tag = blob[off:off + 4][::-1].decode('latin1')
        skip, blen = struct.unpack('<II', blob[off + 4:off + 12])
        if skip < 12:
            break
        tags.setdefault(tag, (off, skip, blen))
        if skip == 12:
            break
        off += skip
    return tags, blob[16:20][::-1].decode('latin1')


def aes_decrypt(data, key_hex, iv_hex, out):
    # img3 的 DATA 长度不一定 16 对齐：只解密 block-aligned 前缀，尾部原样保留
    aligned = len(data) & ~0xf
    tail = data[aligned:]
    data = data[:aligned]
    tmp = out + '.enc'
    open(tmp, 'wb').write(data)
    r = subprocess.run(['openssl', 'enc', '-d', '-aes-256-cbc', '-nopad',
                        '-K', key_hex, '-iv', iv_hex, '-in', tmp, '-out', out],
                       capture_output=True, text=True)
    os.unlink(tmp)
    if tail:
        with open(out, 'ab') as f:
            f.write(tail)
    if r.returncode != 0:
        raise SystemExit(f'openssl failed for {out}: {r.stderr.strip()}')


def main():
    cat = json.load(open(CATALOG))
    fw = cat['firmwares'][0]
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(OUT, 'nand'), exist_ok=True)
    zf = zipfile.ZipFile(IPSW)
    names = set(zf.namelist())

    manifest = {'device': cat['device'], 'firmware': fw['id'], 'images': {}}
    for name, ent in fw['images'].items():
        path = ent['file']
        if path not in names:
            print(f'  [skip] {name}: {path} 不在 IPSW 里')
            continue
        blob = zf.read(path)
        tags, ident = parse_img3(blob)
        if tags and 'DATA' in tags:
            off, skip, blen = tags['DATA']
            data = blob[off + 12: off + 12 + blen]
            enc = 'KBAG' in tags
            out = os.path.join(OUT, f'{name}.payload')
            if enc:
                aes_decrypt(data, ent['key'], ent['iv'], out)
            else:
                open(out, 'wb').write(data)
        else:
            # 内核缓存这类不是 img3：整块就是 LZSS 压缩的 Mach-O
            out = os.path.join(OUT, f'{name}.bin')
            open(out, 'wb').write(blob)
            enc = False
        d = open(out, 'rb').read()
        manifest['images'][name] = {
            'file': os.path.basename(out),
            'size': len(d),
            'sha256': hashlib.sha256(d).hexdigest(),
            'type': ent.get('type'),
            'loaded_at': ent.get('loaded_at'),
            'img3': bool(tags),
            'encrypted': enc,
            'ident': ident,
            'magic': d[:4].hex(),
        }
        print(f'  {name:16s} {len(d):8d} bytes  magic={d[:4].hex()}  '
              f'{"img3/" + ident if tags else "raw"}  {"encrypted->payload" if enc else "plaintext"}')

    json.dump(manifest, open(os.path.join(OUT, 'manifest.json'), 'w'), indent=1)
    print(f'\nmanifest -> {os.path.join(OUT, "manifest.json")}')


if __name__ == '__main__':
    main()
