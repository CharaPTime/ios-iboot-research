#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'v = a5_cfg_3fa0[' not in s:
    anchor = '    uint64_t v = 0;\n'
    assert anchor in s, 'anchor missing'
    add = anchor + '''
    if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2];
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + 0x40) {
        v = a5_pmgr_clock_read(off - 0x3F100000ULL);
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3f10[(off - 0x3F100000ULL) >> 2];
    }
'''
    s = s.replace(anchor, add, 1)
    open(p, 'w').write(s)
    print('read branches inserted')
else:
    print('read branches already present')
PY
grep -n "v = a5_cfg_3fa0\|a5_pmgr_clock_read(off" hw/arm/apple_a5.c
cd build
make -j"$(nproc)" > /tmp/qb28.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb28.log; exit 1; }
echo "build OK"
