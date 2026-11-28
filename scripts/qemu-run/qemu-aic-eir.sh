#!/bin/bash
# 重写 AIC 模型：TIME_LO/HI + 定时器中断 + IACK + 外部中断（EIR）路由/掩码/挂起
set -e
cd "$HOME/qemu-8.2.0"

cat > hw/intc/apple_a5_aic.c <<'EOF'
/*
 * Apple A5/A6X interrupt controller (AIC) — enough for early boot.
 *
 * 寄存器布局来自 iBoot 源码 drivers/apple/aic/include/drivers/aic/aic.h
 *   TIME_LO/HI (0x20/0x28, AIC_VERSION<1)   自由运行计数器
 *   WHOAMI(0x2000) IACK(0x2004) TMR_*(0x2010..0x2020)
 *   EIR_DEST(0x3000+4n) SW_SET(0x4000+4n) SW_CLR(0x4080+4n)
 *   EIR_MASK_SET(0x4100+4n) MASK_CLR(0x4180+4n) INT_RO(0x4200+4n)
 */
#include "qemu/osdep.h"
#include "qemu/log.h"
#include "qemu/timer.h"
#include "hw/irq.h"
#include "hw/sysbus.h"

#define TYPE_APPLE_A5_AIC "apple-a5-aic"
OBJECT_DECLARE_SIMPLE_TYPE(AppleA5AICState, APPLE_A5_AIC)

#define AIC_NUM_SRC   256
#define AIC_NUM_WORDS (AIC_NUM_SRC / 32)
#define AIC_REG_SIZE  0x10000

#define AIC_GLB_CFG    0x0010
#define AIC_TIME_LO    0x0020
#define AIC_TIME_HI    0x0028
#define AIC_WHOAMI_REG 0x2000
#define AIC_IACK_REG   0x2004
#define AIC_TMR_CFG    0x2010
#define AIC_TMR_CNT    0x2014
#define AIC_TMR_ISR    0x2018
#define AIC_TMR_ST_SET 0x201C
#define AIC_TMR_ST_CLR 0x2020

#define AIC_EIR_DEST      0x3000
#define AIC_EIR_SW_SET    0x4000
#define AIC_EIR_SW_CLR    0x4080
#define AIC_EIR_MASK_SET  0x4100
#define AIC_EIR_MASK_CLR  0x4180
#define AIC_EIR_INT_RO    0x4200

#define AIC_TMRCFG_EN  (1u << 0)
#define AIC_GLBCFG_IEN (1u << 0)
#define AIC_TMRISR_PCT (1u << 0)
#define AIC_INT_TMR    0x70001u
#define AIC_INT_EXT    0x10000u
#define AIC_TMR_HZ     24000000ULL

struct AppleA5AICState {
    SysBusDevice parent_obj;
    MemoryRegion iomem;
    qemu_irq cpu_irq;

    uint32_t pending[AIC_NUM_WORDS];   /* 外部源挂起 */
    uint32_t mask[AIC_NUM_WORDS];      /* 1 = 被掩码 */
    uint32_t dest[AIC_NUM_WORDS];
    uint32_t regs[AIC_REG_SIZE / 4];

    QEMUTimer *tmr;
    uint32_t tmr_cfg, tmr_cnt, tmr_isr;
    bool tmr_pending;
    uint32_t glb_cfg;
};

static void aic_update(AppleA5AICState *s);

static void aic_tmr_expire(void *opaque)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);
    s->tmr_pending = true;
    s->tmr_isr |= AIC_TMRISR_PCT;
    s->regs[AIC_TMR_ISR >> 2] = s->tmr_isr;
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

static void aic_update(AppleA5AICState *s)
{
    bool pending = s->tmr_pending;
    int i;

    for (i = 0; i < AIC_NUM_WORDS && !pending; i++) {
        if (s->pending[i] & ~s->mask[i]) {
            pending = true;
        }
    }
    if (!(s->glb_cfg & AIC_GLBCFG_IEN)) {
        pending = false;
    }
    qemu_set_irq(s->cpu_irq, pending);
}

/* 找最高优先级的挂起源；返回向量，0 表示没有 */
static uint32_t aic_next_vector(AppleA5AICState *s)
{
    int i, b;

    if (s->tmr_pending) {
        return AIC_INT_TMR;
    }
    for (i = 0; i < AIC_NUM_WORDS; i++) {
        uint32_t bits = s->pending[i] & ~s->mask[i];
        if (bits) {
            b = ctz32(bits);
            return AIC_INT_EXT | (i * 32 + b);
        }
    }
    return 0;
}

static uint64_t aic_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);

    if (off == AIC_TIME_LO || off == AIC_TIME_HI) {
        uint64_t ticks = (uint64_t)(qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL) *
                                    AIC_TMR_HZ / 1000000000ULL);
        return (off == AIC_TIME_LO) ? (uint32_t)ticks : (uint32_t)(ticks >> 32);
    }
    switch (off) {
    case AIC_WHOAMI_REG:
        return 0;
    case AIC_IACK_REG: {
        uint32_t vec = aic_next_vector(s);
        if (vec == AIC_INT_TMR) {
            s->tmr_pending = false;
            s->tmr_isr &= ~AIC_TMRISR_PCT;
            s->regs[AIC_TMR_ISR >> 2] = s->tmr_isr;
        } else if (vec) {
            uint32_t src = vec & 0xffff;
            s->pending[src / 32] &= ~(1u << (src % 32));
        }
        if (vec) {
            aic_update(s);
        }
        return vec;
    }
    case AIC_TMR_ISR:
        return s->tmr_isr;
    case AIC_TMR_CNT:
        return s->tmr_cnt;
    default:
        break;
    }
    if (off >= AIC_EIR_INT_RO && off < AIC_EIR_INT_RO + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_INT_RO) / 4;
        return s->pending[n] & ~s->mask[n];
    }
    return s->regs[off >> 2];
}

static void aic_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);
    uint32_t v = (uint32_t)val;

    if (off >= AIC_EIR_DEST && off < AIC_EIR_DEST + 4 * AIC_NUM_WORDS) {
        s->dest[(off - AIC_EIR_DEST) / 4] = v;
        return;
    }
    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_SW_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_SET) / 4;
        s->pending[n] |= v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_SW_CLR && off < AIC_EIR_SW_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_CLR) / 4;
        s->pending[n] &= ~v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_SET && off < AIC_EIR_MASK_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_SET) / 4;
        s->mask[n] |= v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_CLR && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_CLR) / 4;
        s->mask[n] &= ~v;
        aic_update(s);
        return;
    }

    switch (off) {
    case AIC_GLB_CFG:
        s->glb_cfg = v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    case AIC_TMR_CFG:
        s->tmr_cfg = v;
        s->regs[off >> 2] = v;
        aic_tmr_arm(s);
        return;
    case AIC_TMR_CNT:
        s->tmr_cnt = v;
        s->regs[off >> 2] = v;
        aic_tmr_arm(s);
        return;
    case AIC_TMR_ISR:
        s->tmr_isr = v;
        s->regs[off >> 2] = v;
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
    s->regs[off >> 2] = v;
}

static const MemoryRegionOps aic_ops = {
    .read = aic_read,
    .write = aic_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 4,
    .valid.max_access_size = 4,
};

static void aic_set_irq(void *opaque, int irq, int level)
{
    AppleA5AICState *s = APPLE_A5_AIC(opaque);

    if (irq < 0 || irq >= AIC_NUM_SRC) {
        return;
    }
    if (level) {
        s->pending[irq / 32] |= 1u << (irq % 32);
    } else {
        s->pending[irq / 32] &= ~(1u << (irq % 32));
    }
    aic_update(s);
}

static void aic_realize(DeviceState *dev, Error **errp)
{
    AppleA5AICState *s = APPLE_A5_AIC(dev);
    SysBusDevice *sbd = SYS_BUS_DEVICE(dev);

    memory_region_init_io(&s->iomem, OBJECT(dev), &aic_ops, s,
                          TYPE_APPLE_A5_AIC, AIC_REG_SIZE);
    sysbus_init_mmio(sbd, &s->iomem);
    sysbus_init_irq(sbd, &s->cpu_irq);
    qdev_init_gpio_in(dev, aic_set_irq, AIC_NUM_SRC);

    s->tmr = timer_new_ns(QEMU_CLOCK_VIRTUAL, aic_tmr_expire, s);
    s->glb_cfg = AIC_GLBCFG_IEN;
}

static void aic_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    dc->realize = aic_realize;
    dc->desc = "Apple AIC (time + timer + EIR)";
}

static const TypeInfo aic_info = {
    .name = TYPE_APPLE_A5_AIC,
    .parent = TYPE_SYS_BUS_DEVICE,
    .instance_size = sizeof(AppleA5AICState),
    .class_init = aic_class_init,
};
static void aic_register_types(void)
{
    type_register_static(&aic_info);
}
type_init(aic_register_types)
EOF

cd build
make -j"$(nproc)" > /tmp/qb45.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:' /tmp/qb45.log; exit 1; }
echo "build OK"
