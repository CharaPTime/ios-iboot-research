#!/bin/bash
# 修正：把写处理加进 a5_unimp_write（不是 read）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

# 1) 移除误插到 read 里的写逻辑
bad = '''    if (off >= 0x3F10C000ULL && off < 0x3F10D000ULL) {
        a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;
        return;
    }
'''
if bad in s:
    s = s.replace(bad, '', 1)

# 2) 插到 write 函数里（锚点用写 scratch 的那行）
anchor = '        a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2] = w;'
assert anchor in s, 'write anchor'
add = '''        a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2] = w;'''
if 'a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;' not in s:
    s = s.replace(anchor, add + '''
        return;''', 1)
    # 在上面先加 C000 块处理
    marker = '''    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        if (off == A5_PMGR_BASE + A5_PMGR_SCRATCH) {'''
    assert marker in s, 'write marker'
    s = s.replace(marker, '''    if (off >= 0x3F10C000ULL && off < 0x3F10D000ULL) {
        a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;
        return;
    }
''' + marker, 1)
open(p, 'w').write(s)
print('fixed write path')
PY
cd build
make -j"$(nproc)" > /tmp/qb89.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb89.log; exit 1; }
echo build OK
