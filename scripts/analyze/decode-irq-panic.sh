#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
python3 - <<'PY'
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin','rb').read()
def cstr(a, n=160):
    off = a - BASE
    end = img.find(b'\0', off)
    return img[off:end][:n].decode('latin1','replace')
for a in (0x9ff2c09c, 0x9ff2c08c, 0x9ff2c0ac, 0x9ff2c11c):
    print(f'0x{a:x}: {cstr(a)!r}')
print()
print('== 附近字符串表 ==')
off = 0x2c070
while off < 0x2c130:
    end = img.find(b'\0', off)
    if end < 0: break
    s = img[off:end]
    if len(s) >= 4 and all(32 <= c < 127 for c in s):
        print(f'  0x{BASE+off:x}: {s.decode("latin1")!r}')
    off = end + 1
PY
echo
echo "== 调用点 0x9ff01500-0x9ff01550 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x1500)) --stop-address=$((0x1550)) "$IMG" | tail -22
