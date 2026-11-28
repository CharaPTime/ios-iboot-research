#!/bin/bash
# 正确插入：在 write 的 scratch 分支之前加 0x3F10C000 读写回环
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

anchor = '''    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        uint32_t w = (uint32_t)val;'''
assert anchor in s, 'write anchor'
add = '''    if (off >= 0x3F10C000ULL && off < 0x3F10D000ULL) {
        a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;
        return;
    }
'''
if 'a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;' not in s:
    s = s.replace(anchor, add + anchor, 1)
    open(p, 'w').write(s)
    print('inserted clock-gate write handling')
else:
    print('already present')
PY
cd build
make -j"$(nproc)" > /tmp/qb90.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb90.log; exit 1; }
echo build OK
