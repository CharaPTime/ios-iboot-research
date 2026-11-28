#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff175a4-0x9ff175e8（除零调用的上一层）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x175a4)) --stop-address=$((0x175e8)) "$IMG" | tail -22
echo
echo "== 这段里用到的字面量池 =="
python3 - <<'PY'
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin','rb').read()
# 反汇编里出现的 pool 地址（形如 (0x17xxx)）由 objdump 打印，这里粗暴扫 0x175c0-0x17600
for a in range(0x175c0, 0x17600, 4):
    off = a
    v = struct.unpack('<I', img[off:off+4])[0]
    if 0x3f000000 <= v <= 0x40000000 or v < 0x1000:
        print(f'  pool 0x{BASE+a:x}: 0x{v:08x}')
PY
