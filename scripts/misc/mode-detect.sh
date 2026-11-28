#!/bin/bash
# Decide whether the 4.3 iBoot binary is ARM or Thumb-2 by looking at the byte
# alignment of `push {..., lr}` encodings (both use 0xe92d, but ARM stores it at
# 4-byte aligned words while Thumb-2 stores it at 2-byte aligned halfwords).
python3 - <<'PY'
d = open('/mnt/e/iOS/ipad2-4.3/out/iBoot.bin', 'rb').read()
arm = thumb = 0
for i in range(len(d) - 4):
    w = d[i:i+4]
    # ARM: stmdb sp!, {..., lr} = 0xe92d4xxx  -> bytes xx 4x 2d e9 at i%4==0
    if i % 4 == 0 and w[2] == 0x2d and w[3] == 0xe9 and (w[1] & 0xf0) == 0x40:
        arm += 1
    # Thumb-2 32-bit: 0xe92d 4xxx stored as halfwords -> 2d e9 xx 4x at i%2==0
    if i % 2 == 0 and w[0] == 0x2d and w[1] == 0xe9 and (w[3] & 0xf0) == 0x40:
        thumb += 1
print('arm-mode push{..lr} words :', arm)
print('thumb-2  push{..lr} words :', thumb)
print('=> code is mostly', 'ARM' if arm > thumb else 'Thumb-2')

# also count the classic "bl" density to sanity check
import re
bl_arm = len(re.findall(rb'\xeb\x00\x00\x..', d))
print('rough 0xEB.. words (ARM bl-ish):', bl_arm)
PY
