#!/bin/bash
# 给 AIC 加"节拍中断"：TMR_CFG/TMR_CNT/TMR_ISR + IACK + WHOAMI（依据 aic.h 与 drivers/apple/aic/aic.c）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'aic_tmr_expire' in s:
    print('already patched'); raise SystemExit

# 1) 寄存器常量
s = s.replace('#define AIC_TIME_LO 0x0020', '''#define AIC_WHOAMI_REG 0x2000
#define AIC_IACK_REG   0x2004
#define AIC_TMR_CFG    0x2010
#define AIC_TMR_CNT    0x2014
#define AIC_TMR_ISR    0x2018
#define AIC_TMR_ST_SET 0x201C
#define AIC_TMR_ST_CLR 0x2020
#define AIC_GLB_CFG    0x0010
#define AIC_TMRCFG_EN  (1u << 0)
#define AIC_GLBCFG_IEN (1u << 0)
#define AIC_TMRISR_PCT (1u << 0)
#define AIC_INT_TMR    0x70000u
#define AIC_TMR_HZ     24000000ULL

#define AIC_TIME_LO 0x0020''', 1)

# 2) 状态字段
s = s.replace('''    /* raw mirror of everything the guest wrote, for debugging */
    uint32_t regs[AIC_REG_SIZE / 4];''', '''    /* raw mirror of everything the guest wrote, for debugging */
    uint32_t regs[AIC_REG_SIZE / 4];

    /* 内建节拍定时器 */
    QEMUTimer *tmr;
    uint32_t tmr_cfg;
    uint32_t tmr_cnt;
    uint32_t tmr_isr;
    bool tmr_pending;
    uint32_t glb_cfg;''', 1)

# 3) 定时器到期回调 + 启动辅助（放在 aic_update 之前）
s = s.replace('''static void aic_update(AppleA5AICState *s)''', '''static void aic_tmr_expire(void *opaque)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);

    s->tmr_pending = true;
    s->tmr_isr |= AIC_TMRISR_PCT;
    s->regs[(AIC_TMR_ISR >> 2)] = s->tmr_isr;
    qemu_log_mask(LOG_UNIMP, "a5-aic: timer expired -> IRQ vector 0x%x\\n", AIC_INT_TMR);
    aic_update(s);
}

static void aic_tmr_arm(AppleA5AICState *s)
{
    uint64_t ns;

    if (!(s->tmr_cfg & AIC_TMRCFG_EN) || s->tmr_cnt == 0) {
        timer_del(s->tmr);
        return;
    }
    ns = (uint64_t)s->tmr_cnt * 1000000000ULL / AIC_TMR_HZ;
    if (ns == 0) {
        ns = 1000;
    }
    timer_mod(s->tmr, qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL) + ns);
}

static void aic_update(AppleA5AICState *s)''', 1)

# 4) aic_update：定时器 pending 也算
s = s.replace('''    for (i = 0; i < AIC_NUM_WORDS; i++) {
        if (s->pending[i] & s->enable[i]) {
            pending = true;
        }
    }''', '''    if (s->tmr_pending) {
        pending = true;
    }
    for (i = 0; i < AIC_NUM_WORDS; i++) {
        if (s->pending[i] & s->enable[i]) {
            pending = true;
        }
    }
    if (!(s->glb_cfg & AIC_GLBCFG_IEN)) {
        pending = false;
    }''', 1)

# 5) 读：WHOAMI / IACK / TMR_ISR / TMR_CNT
s = s.replace('''    qemu_log_mask(LOG_UNIMP, "a5-aic: read  0x%04" HWADDR_PRIx "\\n", off);
    return s->regs[off >> 2];''', '''    switch (off) {
    case AIC_WHOAMI_REG:
        return 0;                       /* cpu0 */
    case AIC_IACK_REG:
        if (s->tmr_pending) {
            s->tmr_pending = false;
            s->tmr_isr &= ~AIC_TMRISR_PCT;
            s->regs[(AIC_TMR_ISR >> 2)] = s->tmr_isr;
            aic_update(s);
            qemu_log_mask(LOG_UNIMP, "a5-aic: IACK -> 0x%x\\n", AIC_INT_TMR);
            return AIC_INT_TMR;
        }
        return 0;
    case AIC_TMR_ISR:
        return s->tmr_isr;
    case AIC_TMR_CNT:
        return s->tmr_cnt;
    default:
        break;
    }
    qemu_log_mask(LOG_UNIMP, "a5-aic: read  0x%04" HWADDR_PRIx "\\n", off);
    return s->regs[off >> 2];''', 1)

# 6) 写：GLB_CFG / TMR_CFG / TMR_CNT / TMR_ISR / ST_SET / ST_CLR
s = s.replace('''    qemu_log_mask(LOG_UNIMP, "a5-aic: write 0x%04" HWADDR_PRIx " = 0x%08"
                  PRIx64 "\\n", off, val);
    s->regs[off >> 2] = val;''', '''    switch (off) {
    case AIC_GLB_CFG:
        s->glb_cfg = (uint32_t)val;
        s->regs[off >> 2] = (uint32_t)val;
        aic_update(s);
        return;
    case AIC_TMR_CFG:
        s->tmr_cfg = (uint32_t)val;
        s->regs[off >> 2] = (uint32_t)val;
        aic_tmr_arm(s);
        return;
    case AIC_TMR_CNT:
        s->tmr_cnt = (uint32_t)val;
        s->regs[off >> 2] = (uint32_t)val;
        aic_tmr_arm(s);
        return;
    case AIC_TMR_ISR:
        s->tmr_isr = (uint32_t)val;
        s->regs[off >> 2] = (uint32_t)val;
        return;
    case AIC_TMR_ST_CLR:
        s->tmr_pending = false;
        s->tmr_isr &= ~AIC_TMRISR_PCT;
        aic_update(s);
        return;
    case AIC_TMR_ST_SET:
        return;
    default:
        break;
    }
    qemu_log_mask(LOG_UNIMP, "a5-aic: write 0x%04" HWADDR_PRIx " = 0x%08"
                  PRIx64 "\\n", off, val);
    s->regs[off >> 2] = val;''', 1)

# 7) realize 里建定时器
s = s.replace('''    /* default: everything enabled, so early boot sees interrupts */''', '''    s->tmr = timer_new_ns(QEMU_CLOCK_VIRTUAL, aic_tmr_expire, s);
    s->glb_cfg = AIC_GLBCFG_IEN;

    /* default: everything enabled, so early boot sees interrupts */''', 1)

open(p, 'w').write(s)
print('patched AIC timer interrupt')
PY
cd build
make -j"$(nproc)" > /tmp/qb18.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb18.log; exit 1; }
echo "build OK"
