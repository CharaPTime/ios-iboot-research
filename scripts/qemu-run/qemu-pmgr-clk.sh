#!/bin/bash
# PMGR 的 0x3F10C000 时钟门控块：加读写回环寄存器文件
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'a5_cfg_3f10c' not in s:
    # 1) 声明
    anchor = 'static uint32_t a5_pmgr_scratch[16] = {'
    assert anchor in s
    s = s.replace(anchor, 'static uint32_t a5_cfg_3f10c[0x1000 / 4];  /* 0x3F10C000 时钟门控块 */\n\n' + anchor, 1)

    # 2) 读
    old_r = '''    } else if (off >= 0x3F101000ULL && off < 0x3F102000ULL) {
        v = 0x000000FFu;      /* 时钟门控/power-state 的 ack 字段 */'''
    new_r = '''    } else if (off >= 0x3F10C000ULL && off < 0x3F10D000ULL) {
        v = a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2];   /* 时钟门控：读写回环 */
    } else if (off >= 0x3F101000ULL && off < 0x3F102000ULL) {
        v = 0x000000FFu;      /* 时钟门控/power-state 的 ack 字段 */'''
    assert old_r in s, 'read anchor'
    s = s.replace(old_r, new_r, 1)

    # 3) 写
    old_w = '''    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {'''
    new_w = '''    if (off >= 0x3F10C000ULL && off < 0x3F10D000ULL) {
        a5_cfg_3f10c[(off - 0x3F10C000ULL) >> 2] = (uint32_t)val;
        return;
    }
    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {'''
    assert old_w in s, 'write anchor'
    s = s.replace(old_w, new_w, 1)
    open(p, 'w').write(s)
    print('added 0x3F10C000 clock-gate register file')
else:
    print('already present')
PY
cd build
make -j"$(nproc)" > /tmp/qb88.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb88.log; exit 1; }
echo build OK
