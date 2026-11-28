#!/bin/bash
# 前面的补丁只加进了函数定义，调用点没插进去（replace 静默失败）。这次带断言重做。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'a5_cfg_3fa0' not in s:
    s = s.replace('static uint32_t a5_pmgr_scratch[8]', '''#define A5_CFG_PAGE_SIZE 0x10000
static uint32_t a5_cfg_3fa0[A5_CFG_PAGE_SIZE / 4];
static uint32_t a5_cfg_3f10[A5_CFG_PAGE_SIZE / 4];
static uint32_t a5_pmgr_scratch[8]''', 1)
    assert 'a5_cfg_3fa0[' in s, 'array insert failed'

read_anchor = '''    uint64_t v = 0;
'''
read_add = '''    uint64_t v = 0;

    if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2];
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + 0x40) {
        v = a5_pmgr_clock_read(off - 0x3F100000ULL);
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3f10[(off - 0x3F100000ULL) >> 2];
    }
'''
if 'a5_cfg_3fa0[(off' not in s:
    assert read_anchor in s
    s = s.replace(read_anchor, read_add, 1)

write_anchor = '''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
'''
write_add = write_anchor + '''    if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2] = (uint32_t)val;
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        a5_cfg_3f10[(off - 0x3F100000ULL) >> 2] = (uint32_t)val;
    }
'''
if 'a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2] = ' not in s:
    assert write_anchor in s
    s = s.replace(write_anchor, write_add, 1)

open(p, 'w').write(s)
print('patched read/write paths (with assertions)')
PY
grep -n "a5_pmgr_clock_read(off" hw/arm/apple_a5.c
grep -c "a5_cfg_3fa0" hw/arm/apple_a5.c
cd build
make -j"$(nproc)" > /tmp/qb27.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb27.log; exit 1; }
echo "build OK"
