#!/usr/bin/env python3
import struct
BASE = 0x9FF00000
img = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()
for a in (0x9ff0157c, 0x9ff01580, 0x9ff01584, 0x9ff01588, 0x9ff0158c, 0x9ff01590):
    off = a - BASE
    v = struct.unpack('<I', img[off:off + 4])[0]
    print(hex(a), '->', hex(v))
