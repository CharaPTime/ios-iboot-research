#!/bin/bash
# 按源码 drivers/apple/aic/include/drivers/aic/aic.h 实现 AIC 的 TIME_LO/HI（0x20/0x28），
# 并把 AIC / UART 映射到源码里的真实地址（0x3F200000 / 0x32500000）。
set -e
cd "$HOME/qemu-8.2.0"

python3 - <<'PY'
# ---- 1) AIC: TIME_LO / TIME_HI ----
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'AIC_TIME_LO' not in s:
    s = s.replace('''#define AIC_NUM_IRQS 128''', '''/* 源码 drivers/apple/aic/include/drivers/aic/aic.h：
 *   AIC_VERSION < 1（A5）时 rAIC_TIME_LO = base + 0x20，rAIC_TIME_HI = base + 0x28
 *   这是 AIC 内建的自由运行计数器，iBoot 用它做延时/超时。 */
#define AIC_TIME_LO 0x0020
#define AIC_TIME_HI 0x0028
#define AIC_TIMER_HZ 24000000ULL

#define AIC_NUM_IRQS 128''', 1)
    s = s.replace('''static uint64_t aic_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);

    qemu_log_mask(LOG_UNIMP, "a5-aic: read  0x%04" HWADDR_PRIx "\\n", off);
    return s->regs[off >> 2];
}''', '''static uint64_t aic_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);

    if (off == AIC_TIME_LO || off == AIC_TIME_HI) {
        uint64_t ticks = (uint64_t)(qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL) *
                                    AIC_TIMER_HZ / 1000000000ULL);
        uint32_t v = (off == AIC_TIME_LO) ? (uint32_t)ticks
                                          : (uint32_t)(ticks >> 32);
        qemu_log_mask(LOG_UNIMP, "a5-aic: read  0x%04" HWADDR_PRIx " (TIME) -> 0x%08x\\n",
                      off, v);
        return v;
    }
    qemu_log_mask(LOG_UNIMP, "a5-aic: read  0x%04" HWADDR_PRIx "\\n", off);
    return s->regs[off >> 2];
}''', 1)
    open(p, 'w').write(s)
    print('patched AIC timer')

# ---- 2) machine: 地址按源码修正 + 去掉 catch-all 里的 timer 特判 ----
p = 'hw/arm/apple_a5.c'
s = open(p).read()
s = s.replace('#define A5_UART0_BASE   0x02500000ULL', '#define A5_UART0_BASE   0x32500000ULL')
s = s.replace('#define A5_AIC_BASE     0x0F200000ULL', '#define A5_AIC_BASE     0x3F200000ULL')
# catch-all 恢复成纯日志（AIC 现在自己提供 TIME_LO/HI）
s = s.replace('''    uint64_t v = 0;
    if (off == 0x3F200020 || off == 0x3F200028) {
        v = a5_tick(off);
    }''', '''    uint64_t v = 0;''')
s = s.replace('''/* [a5_tick] 0x3F200020 / 0x3F200028 是 iBoot 启动时轮询的计数器；
 * 返回虚拟时钟推导的递增值，让它能走出等待循环。 */''', '''/* [a5_tick] 保留注释：0x3F200020/0x3F200028 实际是 AIC 的 TIME_LO/TIME_HI，
 * 已由 hw/intc/apple_a5_aic.c 按源码实现。 */''')
open(p, 'w').write(s)
print('patched machine addresses')
PY

cd build
make -j"$(nproc)" > /tmp/qb9.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb9.log; exit 1; }
echo "build OK"
