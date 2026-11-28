#!/bin/bash
# miu_init 的 "Epoch Mismatch" panic 来自源码 platform/s5l8940x/miu/miu.c:192-195：
#   rPMGR_SCRATCH0 |= epoch << 24;  if ((rPMGR_SCRATCH0 >> 24) != epoch) panic(...)
# PMGR_SCRATCH0 = PMGR_BASE + 0x6000 = 0x3F106000 —— 正是日志里 "写 1 再读回" 的那个地址。
# 修法：让 PMGR 的 scratch 寄存器真正可读写。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'pmgr_scratch' in s:
    print('already patched'); raise SystemExit
s = s.replace('''#define A5_CHIPID_BASE  0x3F500000ULL''', '''#define A5_CHIPID_BASE  0x3F500000ULL
#define A5_PMGR_BASE    0x3F100000ULL
#define A5_PMGR_SCRATCH 0x6000          /* pmgr.h:362  rPMGR_SCRATCH0 */

/* PMGR 的 scratch 寄存器必须能读回写入值，否则 miu_init 的 epoch 校验会 panic */
static uint32_t a5_pmgr_scratch[8];''', 1)
s = s.replace('''static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)
{
    uint64_t v = 0;''', '''static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)
{
    uint64_t v = 0;
    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        v = a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2];
    }''', 1)
s = s.replace('''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{''', '''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2] = (uint32_t)val;
    }''', 1)
open(p, 'w').write(s)
print('patched PMGR scratch registers')
PY
cd build
make -j"$(nproc)" > /tmp/qb12.log 2>&1 || { echo "build FAILED"; grep -m6 -E 'error:|Error [0-9]' /tmp/qb12.log; exit 1; }
echo "build OK"
