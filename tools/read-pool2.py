#!/usr/bin/env python3
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()
for a in (0x17610, 0x17614, 0x17618):
    v = struct.unpack('<I', img[a:a + 4])[0]
    print(f'pool 0x{BASE+a:x} -> 0x{v:08x}')
print()
print('== 0x9ff2a598 附近（被调用的除法辅助）==')
PY
