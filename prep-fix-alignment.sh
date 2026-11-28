#!/bin/bash
set -e
cd /mnt/e/iOS/iboot-build
python3 - <<'PY'
p = 'prep-ipad2-firmware.py'
s = open(p).read()
if 'block-aligned' not in s:
    s = s.replace('''def aes_decrypt(data, key_hex, iv_hex, out):
    tmp = out + '.enc'
    open(tmp, 'wb').write(data)''', '''def aes_decrypt(data, key_hex, iv_hex, out):
    # img3 的 DATA 长度不一定 16 对齐：只解密 block-aligned 前缀，尾部原样保留
    aligned = len(data) & ~0xf
    tail = data[aligned:]
    data = data[:aligned]
    tmp = out + '.enc'
    open(tmp, 'wb').write(data)''', 1)
    s = s.replace('''    os.unlink(tmp)
    if r.returncode != 0:''', '''    os.unlink(tmp)
    if tail:
        with open(out, 'ab') as f:
            f.write(tail)
    if r.returncode != 0:''', 1)
    open(p, 'w').write(s)
    print('patched: decrypt block-aligned prefix + keep tail')
PY
python3 prep-ipad2-firmware.py
