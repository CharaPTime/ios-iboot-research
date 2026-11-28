#!/bin/bash
# 精确修复：只删掉 read 函数里的误插块
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
marker = 'static void a5_unimp_write'
i = s.find(marker)
assert i > 0
head, tail = s[:i], s[i:]

bad = '''    if (off >= 0x3F10C000ULL && off < 0x3F10D000ULL) {
        a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;
        return;
    }
'''
n = head.count(bad)
head = head.replace(bad, '')
print('removed', n, 'bad block(s) from read function')

open(p, 'w').write(head + tail)
PY
cd build
make -j"$(nproc)" > /tmp/qb91.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb91.log; exit 1; }
echo build OK
