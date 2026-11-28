#!/usr/bin/env python3
"""
用源码 lib/image/image3/Image3Format.h 的**真实布局**重新解析 iOS 9.0 的 img3：
  Image3ObjectHeader: ihMagic, ihSkipDistance, ihBufferLength, ihSignedLength, ihType  (20B)
  Image3TagHeader   : itTag, itSkipDistance, itBufferLength                            (12B)
  Image3TagKBAG     : kbSelector, kbKeySize, kbIVBytes[16], kbKeyBytes[32]            (56B)
并对**未加密**的 DeviceTree 做属性核对。
"""
import os, struct, sys, zipfile

IPSW = os.path.expanduser('~/ipsw/iPad2,1_9.0_13A344_Restore.ipsw')
OUT = os.path.expanduser('~/ipsw/x')
os.makedirs(OUT, exist_ok=True)
zf = zipfile.ZipFile(IPSW)


def parse(blob, name):
    magic, skip, buflen, signed_len, itype = struct.unpack('<IIIII', blob[:20])
    ident = struct.pack('>I', itype).decode('latin1')
    print(f'== {name} ==')
    print(f'  magic=0x{magic:08x} ("{struct.pack(">I", magic).decode("latin1")}")  ihType={ident!r}')
    print(f'  ihSkipDistance=0x{skip:x}  ihBufferLength=0x{buflen:x}  ihSignedLength=0x{signed_len:x}')
    print(f'  file size=0x{len(blob):x}   signed==buffer: {signed_len == buflen} (True = 未个性化/无 SHSH 尾)')
    off, tags = 20, []
    while off + 12 <= len(blob):
        tag = blob[off:off + 4][::-1].decode('latin1')
        tskip, tlen = struct.unpack('<II', blob[off + 4:off + 12])
        if tskip < 12 or off + tskip > len(blob):
            print(f'  [stop] {tag!r} skip=0x{tskip:x}'); break
        tags.append((tag, off, tskip, tlen))
        if tskip == 12:
            break
        off += tskip
    payload = None
    for tag, o, tskip, tlen in tags:
        val = ''
        body = blob[o + 12:o + 12 + tlen]
        if tag == 'TYPE':
            val = ' = ' + body.decode('latin1')
        elif tag == 'VERS':
            val = ' = ' + body.rstrip(b'\x00').decode('latin1')
        elif tag in ('SEPO', 'CHIP', 'BORD', 'SDOM', 'PROD', 'CEPO'):
            val = ' = 0x%x' % struct.unpack('<I', body[:4])[0]
        elif tag == 'KBAG':
            sel, ksize = struct.unpack('<II', body[:8])
            iv, key = body[8:24], body[24:56]
            val = f' selector={sel} ({"ChipUnique" if sel == 1 else "ChipUniqueDev" if sel == 2 else "?"}) keySize={ksize} iv={iv.hex()} wrappedKey={key.hex()[:16]}…'
        elif tag == 'DATA':
            payload = body
            val = f' first8={body[:8]!r}'
        print(f'  {tag:5s} off=0x{o:x} tagLen=0x{tskip:x} bufLen=0x{tlen:x}{val}')
    enc = any(t[0] == 'KBAG' for t in tags)
    print('  => ' + ('ENCRYPTED payload (GID key needed)' if enc else 'PLAINTEXT payload'))
    return payload, enc


# --- 1) iBoot / LLB / iBSS / DeviceTree ---
targets = {
    'iBoot': 'Firmware/all_flash/all_flash.k93ap.production/iBoot.k93.RELEASE.img3',
    'LLB': 'Firmware/all_flash/all_flash.k93ap.production/LLB.k93.RELEASE.img3',
    'iBSS': 'Firmware/dfu/iBSS.k93.RELEASE.dfu',
    'iBEC': 'Firmware/dfu/iBEC.k93.RELEASE.dfu',
    'DeviceTree': 'Firmware/all_flash/all_flash.k93ap.production/DeviceTree.k93ap.img3',
}
for name, path in targets.items():
    blob = zf.read(path)
    open(os.path.join(OUT, os.path.basename(path)), 'wb').write(blob)
    payload, enc = parse(blob, name)
    if payload and not enc:
        p = os.path.join(OUT, name + '.payload')
        open(p, 'wb').write(payload)
        print(f'  payload -> {p} ({len(payload)} bytes)')
    print()

# --- 2) DeviceTree 属性核对（对应 target/ipad2/init.c 里的 FindNode/FindProperty） ---
dt = os.path.join(OUT, 'DeviceTree.payload')
if os.path.exists(dt):
    data = open(dt, 'rb').read()
    print('== DeviceTree payload ==')
    print('  first 16 bytes:', data[:16].hex(), ' magic:', data[:4])
    props = [b'arm-io/dwi', b'voltages-buck0', b'voltages-buck2', b'arm-io/clcd', b'backlight',
             b'arm-io/i2c1/prox', b'prox-bottom-calibration', b'arm-io/i2c2/als', b'alsCalibration',
             b'arm-io/isp', b'camera-calibration', b'usb-input-limit-max', b'multi-touch', b'baseband']
    for p in props:
        print(f'  {"FOUND " if p in data else "absent"} {p.decode()}')
