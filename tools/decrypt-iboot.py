#!/usr/bin/env python3
"""
decrypt-iboot.py —— 从 img3 里解出 iBoot/LLB 的 Mach-O payload。

用法:
  decrypt-iboot.py <file.img3> <keyhex> <ivhex> [out.bin]
  decrypt-iboot.py --selftest <known_plaintext.bin>

说明:
 * 只处理 img3(DATA 标签) 的情况；key/iv 必须是**payload 的 AES-256-CBC 密钥**，
   即 iPhone Wiki "Firmware Keys" 页面上 iBoot 行的 iv/key（不是 KBAG 里被 GID 包裹的那段）。
 * 解密用 openssl（AES-256-CBC，无 padding），解出后校验 Mach-O magic。
"""
import os, struct, subprocess, sys, tempfile

MACHO = {0xfeedface: 'MH_MAGIC (32-bit)', 0xfeedfacf: 'MH_MAGIC_64', 0xcafebabe: 'FAT'}


def parse_img3(blob):
    magic = struct.unpack('<I', blob[:4])[0]
    if magic != 0x496d6733:          # 'Img3'
        raise SystemExit('not an img3: 0x%08x' % magic)
    itype = blob[16:20][::-1].decode('latin1')
    off, tags = 20, {}
    while off + 12 <= len(blob):
        tag = blob[off:off + 4][::-1].decode('latin1')
        skip, blen = struct.unpack('<II', blob[off + 4:off + 12])
        if skip < 12:
            break
        tags.setdefault(tag, []).append((off, skip, blen))
        if skip == 12:
            break
        off += skip
    return itype, tags


def aes_decrypt(data, key_hex, iv_hex, out):
    with tempfile.NamedTemporaryFile(delete=False) as tf:
        tf.write(data)
        src = tf.name
    try:
        r = subprocess.run(['openssl', 'enc', '-d', '-aes-256-cbc', '-nopad',
                            '-K', key_hex, '-iv', iv_hex, '-in', src, '-out', out],
                           capture_output=True, text=True)
        if r.returncode != 0:
            raise SystemExit('openssl failed: ' + r.stderr.strip())
    finally:
        os.unlink(src)


def macho_info(path):
    d = open(path, 'rb').read(32)
    if len(d) < 32:
        return None
    m = struct.unpack('<I', d[:4])[0]
    name = MACHO.get(m)
    if not name:
        return None
    cputype, cpusub, ftype, ncmds, sizeofcmds, flags = struct.unpack('<iiIIII', d[4:28])
    return name, cputype, ftype, ncmds, sizeofcmds, flags


def selftest(plain):
    """用随机 key/iv 加密一段明文，再用手上的解密流程解回来，比对是否一致"""
    plaintext = open(plain, 'rb').read()
    plaintext = plaintext[:len(plaintext) // 16 * 16]
    key_hex = '000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f'
    iv_hex = 'f0e0d0c0b0a090807060504030201000'
    with tempfile.NamedTemporaryFile(delete=False, suffix='.enc') as tf:
        enc = tf.name
    with tempfile.NamedTemporaryFile(delete=False, suffix='.in') as tf:
        tf.write(plaintext)
        inp = tf.name
    try:
        r = subprocess.run(['openssl', 'enc', '-e', '-aes-256-cbc', '-nopad',
                            '-K', key_hex, '-iv', iv_hex, '-in', inp, '-out', enc],
                           capture_output=True, text=True)
        assert r.returncode == 0, r.stderr
        out = enc + '.dec'
        aes_decrypt(open(enc, 'rb').read(), key_hex, iv_hex, out)
        back = open(out, 'rb').read()
        print('roundtrip:', 'OK' if back == plaintext else 'MISMATCH',
              f'({len(plaintext)} bytes)')
        os.unlink(out)
    finally:
        os.unlink(inp)
        os.unlink(enc)


if len(sys.argv) >= 3 and sys.argv[1] == '--selftest':
    selftest(sys.argv[2])
    raise SystemExit(0)

if len(sys.argv) < 4:
    raise SystemExit(__doc__)

src, key_hex, iv_hex = sys.argv[1], sys.argv[2].strip().lower(), sys.argv[3].strip().lower()
out = sys.argv[4] if len(sys.argv) > 4 else src + '.payload'
blob = open(src, 'rb').read()
itype, tags = parse_img3(blob)
if 'DATA' not in tags:
    raise SystemExit('no DATA tag')
off, skip, blen = tags['DATA'][0]
data = blob[off + 12: off + 12 + blen]
print(f'img3 type={itype!r} DATA=0x{blen:x} bytes  key={key_hex[:8]}… iv={iv_hex[:8]}…')
aes_decrypt(data, key_hex, iv_hex, out)
info = macho_info(out)
if info:
    name, cputype, ftype, ncmds, sizeofcmds, flags = info
    print(f'OK -> {out}\n  Mach-O: {name}  cputype={cputype} filetype={ftype} '
          f'ncmds={ncmds} sizeofcmds={sizeofcmds} flags=0x{flags:x}')
else:
    print(f'decrypted -> {out}, but magic is {open(out, "rb").read(4).hex()} (not Mach-O) -> wrong key/iv?')
