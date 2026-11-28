#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff09240-0x9ff092c0 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x9240)) --stop-address=$((0x92c0)) "$IMG" | tail -34
echo
echo "== 找 'dtre' 魔数与设备树引用 =="
python3 - <<'PY'
import re
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin','rb').read()
for magic in (b'dtre', b'FDT\xd0', b'\xd0\x0d\xfe\xed'):
    i = 0
    while True:
        i = img.find(magic, i)
        if i < 0:
            break
        print(f'  {magic!r} @ 0x{BASE+i:x}')
        i += 1
PY
