#!/bin/bash
# I2C 最小状态机 + 挂在总线上的迷你 PMU（Dialog D1946 的替身）
set -e
cd "$HOME/qemu-8.2.0"
cat > hw/misc/apple_a5_iic.c <<'EOF'
/*
 * Apple A5 / S5L8940X I2C controller — minimal state machine + tiny PMU.
 *
 * 语义依据 iBoot 源码：
 *   drivers/apple/iic/iic.h   寄存器：MTXFIFO(0x00) MRXFIFO(0x04) MCNT(0x08)
 *                                     XFSTA(0x0C) SMSTA(0x14) IMASK(0x18)
 *                                     CTL(0x1C) VERSION(0x28) FILTER(0x38)
 *   drivers/apple/iic/iic.c   写事务： SMSTA=xen|mtn; MTXFIFO=WRITE|START|addr;
 *                                     ... 数据 ... 最后一字节 |= STOP
 *                             读事务： MTXFIFO=START|addr|1; MTXFIFO=READ|STOP|len;
 *                                     while (MRXFIFO & EMPTY) ...
 *
 * 状态机：IDLE -> START(direction) -> TX/RX -> STOP -> DONE
 *         SMSTA 在 DONE 时置 xen|mtn；XFSTA 回到 idle。
 * PMU：一个 256 字节寄存器文件，写事务的 (reg,value) 落到这里，读事务从中取。
 */
#include "qemu/osdep.h"
#include "qemu/log.h"
#include "hw/irq.h"
#include "hw/sysbus.h"

#define TYPE_APPLE_A5_IIC "apple-a5-iic"
OBJECT_DECLARE_SIMPLE_TYPE(AppleA5IICState, APPLE_A5_IIC)

#define IIC_REG_SIZE 0x1000

#define R_MTXFIFO 0x00
#define R_MRXFIFO 0x04
#define R_MCNT    0x08
#define R_XFSTA   0x0C
#define R_SMSTA   0x14
#define R_IMASK   0x18
#define R_CTL     0x1C
#define R_VERSION 0x28
#define R_FILTER  0x38

#define MTXFIFO_WRITE (0u << 10)
#define MTXFIFO_READ  (1u << 10)
#define MTXFIFO_STOP  (1u << 9)
#define MTXFIFO_START (1u << 8)
#define MTXFIFO_DATA(d) ((d) & 0xff)

#define MRXFIFO_EMPTY (1u << 8)

#define SMSTA_XIP (1u << 28)
#define SMSTA_XEN (1u << 27)
#define SMSTA_JAM (1u << 24)
#define SMSTA_MTO (1u << 23)
#define SMSTA_MTN (1u << 21)
#define SMSTA_MRF (1u << 20)

#define PMU_REGS 256

typedef enum { IIC_IDLE, IIC_TX, IIC_RX } iic_state_t;

struct AppleA5IICState {
    SysBusDevice parent_obj;
    MemoryRegion iomem;

    iic_state_t state;
    bool     reading;
    uint32_t reg_ptr;          /* PMU 寄存器指针（写事务里第一个数据字节） */
    bool     have_reg;
    uint32_t imask, ctl, filter, version;

    /* RX FIFO */
    uint8_t  rx[8];
    int      rx_head, rx_tail;

    /* counts */
    uint32_t tx_bytes, rx_bytes;

    /* status */
    uint32_t smsta, xfsta;

    /* 迷你 PMU 寄存器文件 */
    uint8_t  pmu[PMU_REGS];
};

static void rx_push(AppleA5IICState *s, uint8_t v)
{
    if (((s->rx_head + 1) % (int)sizeof(s->rx)) != s->rx_tail) {
        s->rx[s->rx_head] = v;
        s->rx_head = (s->rx_head + 1) % (int)sizeof(s->rx);
    }
}

static int rx_empty(AppleA5IICState *s) { return s->rx_head == s->rx_tail; }

static uint8_t rx_pop(AppleA5IICState *s)
{
    uint8_t v = s->rx[s->rx_tail];
    s->rx_tail = (s->rx_tail + 1) % (int)sizeof(s->rx);
    return v;
}

static uint8_t pmu_read(AppleA5IICState *s, uint32_t reg)
{
    return s->pmu[reg & (PMU_REGS - 1)];
}

static void pmu_write(AppleA5IICState *s, uint32_t reg, uint8_t v)
{
    s->pmu[reg & (PMU_REGS - 1)] = v;
}

static uint64_t iic_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5IICState *s = APPLE_A5_IIC(opaque);

    switch (off) {
    case R_MTXFIFO:
        return 0;
    case R_MRXFIFO: {
        uint32_t v;
        if (rx_empty(s)) {
            v = MRXFIFO_EMPTY;
        } else {
            v = rx_pop(s);
            s->rx_bytes++;
            if (rx_empty(s)) {
                s->smsta &= ~SMSTA_MRF;
            }
        }
        return v;
    }
    case R_MCNT:
        return ((s->rx_bytes & 0xff) << 8) | (s->tx_bytes & 0xff);
    case R_XFSTA:
        return s->xfsta;
    case R_SMSTA:
        return s->smsta;
    case R_IMASK:
        return s->imask;
    case R_CTL:
        return s->ctl;
    case R_VERSION:
        return s->version;
    case R_FILTER:
        return s->filter;
    default:
        qemu_log_mask(LOG_UNIMP, "a5-iic: read 0x%" HWADDR_PRIx "\n", off);
        return 0;
    }
}

static void iic_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    AppleA5IICState *s = APPLE_A5_IIC(opaque);
    uint32_t v32 = (uint32_t)val;

    switch (off) {
    case R_MTXFIFO:
        if (v32 & MTXFIFO_START) {
            /* 起始：数据字节是设备地址，bit0 = 方向 */
            s->reading = (v32 & 0x1) != 0;
            s->state = s->reading ? IIC_RX : IIC_TX;
            s->have_reg = false;
            s->smsta = SMSTA_XEN | SMSTA_XIP;
            s->xfsta = (1u << 28);      /* 状态机：active */
            if (!s->reading) {
                s->tx_bytes = 1;
            } else {
                s->rx_bytes = 0;
            }
            return;
        }
        if (v32 & MTXFIFO_READ) {
            /* 读请求：数据字节是长度 */
            int n = v32 & 0xff;
            int i;
            for (i = 0; i < n; i++) {
                uint8_t b = s->have_reg ? pmu_read(s, s->reg_ptr)
                                        : pmu_read(s, s->reg_ptr);
                rx_push(s, b);
                if (s->have_reg) {
                    s->reg_ptr = (s->reg_ptr + 1) & (PMU_REGS - 1);
                }
            }
            s->smsta |= SMSTA_MRF;
            s->xfsta = 0;
            if (v32 & MTXFIFO_STOP) {
                s->state = IIC_IDLE;
                s->smsta = SMSTA_XEN | SMSTA_MTN;
            }
            return;
        }
        /* 普通数据字节 */
        if (s->state == IIC_TX) {
            uint8_t b = MTXFIFO_DATA(v32);
            if (!s->have_reg) {
                s->reg_ptr = b;
                s->have_reg = true;
            } else {
                pmu_write(s, s->reg_ptr, b);
                s->reg_ptr = (s->reg_ptr + 1) & (PMU_REGS - 1);
            }
            s->tx_bytes++;
        }
        if (v32 & MTXFIFO_STOP) {
            s->state = IIC_IDLE;
            s->xfsta = 0;
            s->smsta = SMSTA_XEN | SMSTA_MTN;
        }
        return;
    case R_SMSTA:
        s->smsta = v32;
        return;
    case R_IMASK:
        s->imask = v32;
        return;
    case R_CTL:
        s->ctl = v32;
        return;
    case R_FILTER:
        s->filter = v32;
        return;
    default:
        qemu_log_mask(LOG_UNIMP, "a5-iic: write 0x%" HWADDR_PRIx " = 0x%08x\n",
                      off, v32);
        return;
    }
}

static const MemoryRegionOps iic_ops = {
    .read = iic_read,
    .write = iic_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 4,
    .valid.max_access_size = 4,
};

static void iic_realize(DeviceState *dev, Error **errp)
{
    AppleA5IICState *s = APPLE_A5_IIC(dev);
    SysBusDevice *sbd = SYS_BUS_DEVICE(dev);

    memory_region_init_io(&s->iomem, OBJECT(dev), &iic_ops, s,
                          TYPE_APPLE_A5_IIC, IIC_REG_SIZE);
    sysbus_init_mmio(sbd, &s->iomem);

    s->state = IIC_IDLE;
    s->version = 3;
    s->rx_head = s->rx_tail = 0;
    /* PMU 的芯片 ID（随便给一个非零值，后面按 iBoot 的期望再调） */
    s->pmu[0x00] = 0xd0;
    s->pmu[0x01] = 0x19;
}

static void iic_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    dc->realize = iic_realize;
    dc->desc = "Apple A5 I2C (state machine + mini PMU)";
}

static const TypeInfo iic_info = {
    .name = TYPE_APPLE_A5_IIC,
    .parent = TYPE_SYS_BUS_DEVICE,
    .instance_size = sizeof(AppleA5IICState),
    .class_init = iic_class_init,
};
static void iic_register_types(void)
{
    type_register_static(&iic_info);
}
type_init(iic_register_types)
EOF
cd build
make -j"$(nproc)" > /tmp/qb21.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb21.log; exit 1; }
echo "build OK"
