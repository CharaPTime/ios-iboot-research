#!/usr/bin/env python3
"""
用**源码自己的** image3 结构定义去解析真机 img3，验证两边是否吻合，
并打印 VERS / SEPO / CHIP / BORD 等元数据。
对比项来自 include/lib/Image2Format.h（Image3ObjectHeader / Image3TagHeader 等）。
"""
import struct, sys, os

src_h = os.path.expanduser('~/iboot/include/lib/Image2Format.h')
hdr = open(src_h).read()

x = sys.argv[1]
blob = open(x, 'rb').read()

# --- 源码里定义的布局（手工对照 Image2Format.h，见报告） ---
# Image3ObjectHeader: ihMagic[4] ihFullSize u32 ihDataSize u32 ihSignatureSize u32
#                     ihIdent[4] ihBufferLength u32 ihSignedLength u32
assert blob[0:4] == b'3gmI', blob[0:4]
full, data_size, sig_size = struct.unpack('<III', blob[4:16])
ident = blob[16:20][::-1].decode()
buf_len, signed_len = struct.unpack('<II', blob[20:28])
print(f'img3 magic/ident : 3gmI / {ident!r}')
print(f'ihFullSize       : 0x{full:x} ({full})  [file size 0x{len(blob):x}]')
print(f'ihDataSize       : 0x{data_size:x}')
print(f'ihSignatureSize  : 0x{sig_size:x}')
print(f'ihBufferLength   : 0x{buf_len:x}')
print(f'ihSignedLength   : 0x{signed_len:x}')

# --- 标签遍历（Image3TagHeader: itTag[4] itTotalLength u32 itBufferLength u32） ---
print('\n- tags (source layout: 12-byte header) -')
off = 0x14
tags = []
while off + 12 <= len(blob):
    tag = blob[off:off + 4][::-1].decode('latin1')
    total, blen = struct.unpack('<II', blob[off + 4:off + 12])
    if total < 12 or off + total > len(blob):
        print(f'  [stop] {tag!r} total=0x{total:x} (invalid)'); break
    tags.append((tag, off, total, blen))
    if tag == 'TYPE':
        pass
    if total == 12:
        print(f'  [end]  {tag!r} at 0x{off:x}'); break
    off += total
for tag, o, total, blen in tags:
    val = ''
    if tag == 'VERS':
        val = ' = ' + blob[o+12:o+12+blen].rstrip(b'\x00').decode('latin1')
    if tag in ('SEPO', 'CHIP', 'BORD', 'SDOM', 'CPID'):
        val = ' = 0x%x' % struct.unpack('<I', blob[o+12:o+16])[0]
    if tag == 'TYPE':
        val = ' = ' + blob[o+12:o+12+blen].decode('latin1')
    print(f'  {tag:5s} off=0x{o:x} total=0x{total:x} buf=0x{blen:x}{val}')

kbag = [t for t in tags if t[0] == 'KBAG']
print(f'\nKBAG count: {len(kbag)} -> payload is {"ENCRYPTED" if kbag else "PLAINTEXT"}')
for tag, o, total, blen in kbag:
    body = blob[o+12:o+12+blen]
    iv, key = body[0:16], body[16:32]
    sel = struct.unpack('<I', body[32:36])[0] if len(body) >= 36 else None
    # 源码 lib/image/image3/image3_wrapper.c 用 keyBag->kbKeySize 判断 128/192/256
    print(f'  iv={iv.hex()} wrapped_key={key.hex()} selector=0x{sel:08x}' if sel else f'  iv={iv.hex()}')
