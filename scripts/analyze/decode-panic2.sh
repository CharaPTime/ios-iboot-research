#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
python3 - <<'PY'
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin','rb').read()
def cstr(a, n=200):
    off = a - BASE
    if off < 0 or off >= len(img): return '<oob>'
    end = img.find(b'\0', off)
    return img[off:end][:n].decode('latin1','replace')
for a in (0x9ff347b0, 0x9ff347a0):
    print(f'0x{a:x}: {cstr(a)!r}')
PY
echo
echo "== panic 调用点 0x9ff2a4d0-0x9ff2a510 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x2a4d0)) --stop-address=$((0x2a510)) "$IMG" | tail -18
