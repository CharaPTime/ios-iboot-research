#!/bin/bash
# DSIM 状态机：读时按阶段返回不同值，写时重置
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

old_read = '''static uint64_t a5_dsim_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-dsim: read 0x%03" HWADDR_PRIx "\\n", off);
    /* bit20 置位（表示"就绪"），其余清零（让"等清零"的轮询也能过） */
    return 0x00100000u;
}'''
new_read = '''/* DSIM 状态机：iBoot 在不同阶段等待不同的位组合，静态值无法同时满足，
 * 这里按"读一次前进一个阶段"来模拟真实控制器的状态迁移。 */
static unsigned a5_dsim_phase;

static uint64_t a5_dsim_read(void *opaque, hwaddr off, unsigned size)
{
    uint32_t v;

    switch (a5_dsim_phase) {
    case 0:  v = 0x00000000u; break;            /* 等某位清零 */
    case 1:  v = 0x00100000u; break;            /* 等 bit20 置位 */
    case 2:  v = 0x00100000u | 0x0000010fu; break; /* 等 0x10F 全置 */
    default: v = 0x00100000u | 0x0000010fu; break;
    }
    if (a5_dsim_phase < 3) {
        a5_dsim_phase++;
    }
    qemu_log_mask(LOG_UNIMP, "a5-dsim: read 0x%03" HWADDR_PRIx " -> 0x%08x (phase %u)\\n",
                  off, v, a5_dsim_phase);
    return v;
}'''
assert old_read in s, 'dsim read not found'
s = s.replace(old_read, new_read, 1)

old_w = '''static void a5_dsim_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-dsim: write 0x%03" HWADDR_PRIx " = 0x%08"
                  PRIx64 "\\n", off, val);
}'''
new_w = '''static void a5_dsim_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    a5_dsim_phase = 0;   /* 每次配置都重新开始一次状态迁移 */
    qemu_log_mask(LOG_UNIMP, "a5-dsim: write 0x%03" HWADDR_PRIx " = 0x%08"
                  PRIx64 "\\n", off, val);
}'''
assert old_w in s
s = s.replace(old_w, new_w, 1)
open(p, 'w').write(s)
print('DSIM state machine installed')
PY
cd build
make -j"$(nproc)" > /tmp/qb57.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb57.log; exit 1; }
echo build OK
