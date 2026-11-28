#!/usr/bin/env bash
# 扫描并修补 iBoot 里所有 "cp15, opc1=1, CRn=15" 的实现定义指令：
#   MCR(写) -> nop.w ; MRC(读) -> movs r0,#0 ; nop
set -e
python3 - <<'PY'
import struct
src = '/home/dev/ipsw/ipad4/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = bytearray(open(src, 'rb').read())
base = 0x9FF00000

hits = []
for off in range(0, len(data) - 4, 2):          # Thumb 指令可按半字对齐
    w = struct.unpack_from('<I', data, off)[0]
    if (w & 0xFFF00F00) == 0xEE300F00:          # cp15, opc1=1, CRn=15, coproc=15
        hits.append((off, w))

print(f'找到 {len(hits)} 条:')
for off, w in hits:
    print(f'  0x{base+off:08x}  {w:08x}')

for off, w in hits:
    is_read = (w >> 20) & 1
    if is_read:
        data[off:off+4] = bytes.fromhex('0020 00bf'.replace(' ', ''))
    else:
        data[off:off+4] = bytes.fromhex('f3af8000')
open(dst, 'wb').write(data)
print('wrote', dst, len(data))
PY
