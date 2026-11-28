#!/bin/bash
# 最小 I2C 控制器（i2c0/1/2 @ 0x332/0x333/0x334），语义依据 drivers/apple/iic/iic.c
set -e
cd "$HOME/qemu-8.2.0"

cat > hw/misc/apple_a5_iic.c <<'EOF'
/*
 * Apple A5 / S5L8940X I2C controller — minimal polled model.
 *
 * 语义来自 iBoot 源码 drivers/apple/iic/iic.c：
 *   write: SMSTA = xen|mtn; MTXFIFO = WRITE|START|addr; ... ; 最后一个字节带 STOP
 *          然后 SPIN_W_TMO_WHILE(!(SMSTA & xen))  —— 等 xen
 *   read : MTXFIFO = START|addr|1; MTXFIFO = READ|STOP|len
 *          while (MRXFIFO & EMPTY) ...        —— 等数据
 *
 * 这个模型不做真的总线事务，只是让上述轮询立刻满足（xen 常置、FIFO 非空）。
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

#define SMSTA_XEN (1u << 27)
#define SMSTA_MTN (1u << 21)

struct AppleA5IICState {
    SysBusDevice parent_obj;
    MemoryRegion iomem;
    uint32_t smsta;
    uint32_t imask;
    uint32_t ctl;
    uint32_t filter;
    uint32_t rx_data;
    bool rx_empty;
    uint32_t tx_bytes;
};

static uint64_t iic_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5IICState *s = APPLE_A5_IIC(opaque);

    switch (off) {
    case R_MTXFIFO:
        return 0;
    case R_MRXFIFO: {
        uint32_t v;
        if (s->rx_empty) {
            v = MRXFIFO_EMPTY;
        } else {
            v = s->rx_data & 0xff;
            s->rx_empty = true;
        }
        return v;
    }
    case R_MCNT:
        return s->tx_bytes & 0xffff;
    case R_XFSTA:
        return 0;                       /* idle */
    case R_SMSTA:
        return s->smsta;
    case R_IMASK:
        return s->imask;
    case R_CTL:
        return s->ctl;
    case R_VERSION:
        return 3;                       /* 版本号给个非零值 */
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

    switch (off) {
    case R_MTXFIFO:
        s->tx_bytes++;
        if (val & MTXFIFO_READ) {
            s->rx_data = 0;             /* PMU 应答字节（先用 0） */
            s->rx_empty = false;
        }
        if (val & MTXFIFO_STOP) {
            s->smsta = SMSTA_XEN;       /* 事务"完成"：xen 置位、无 NAK */
        }
        return;
    case R_SMSTA:
        s->smsta = (uint32_t)val;
        return;
    case R_IMASK:
        s->imask = (uint32_t)val;
        return;
    case R_CTL:
        s->ctl = (uint32_t)val;
        return;
    case R_FILTER:
        s->filter = (uint32_t)val;
        return;
    default:
        qemu_log_mask(LOG_UNIMP, "a5-iic: write 0x%" HWADDR_PRIx " = 0x%08"
                      PRIx64 "\n", off, val);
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
    s->rx_empty = true;
    s->smsta = 0;
}

static void iic_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    dc->realize = iic_realize;
    dc->desc = "Apple A5 I2C (minimal)";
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

python3 - <<'PY'
# Kconfig + meson
p = 'hw/misc/Kconfig'
s = open(p).read()
if 'APPLE_A5_IIC' not in s:
    s += '''
config APPLE_A5_IIC
    bool
'''
    open(p, 'w').write(s)

p = 'hw/misc/meson.build'
s = open(p).read()
if 'apple_a5_iic.c' not in s:
    s += "\nsystem_ss.add(when: 'CONFIG_APPLE_A5_IIC', if_true: files('apple_a5_iic.c'))\n"
    open(p, 'w').write(s)

p = 'hw/arm/Kconfig'
s = open(p).read()
s = s.replace('''config APPLE_A5
    bool
    select PL310''', '''config APPLE_A5
    bool
    select PL310
    select APPLE_A5_IIC''')
open(p, 'w').write(s)

# machine: 3 个 I2C
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'APPLE_A5_IIC_BASES' not in s:
    s = s.replace('''static const hwaddr A5_UART_BASES[7] = {''',
'''/* 源码 hwregbase.h:72-74：IIC 基址 0x33200000，间距 0x100000，共 3 个 */
static const hwaddr APPLE_A5_IIC_BASES[3] = { 0x33200000, 0x33300000, 0x33400000 };

static const hwaddr A5_UART_BASES[7] = {''', 1)
    s = s.replace('''    /* 7 个 UART，只有 UART0 接 -serial 后端 */''',
'''    /* 3 个 I2C */
    for (i = 0; i < 3; i++) {
        DeviceState *iic = qdev_new("apple-a5-iic");
        sysbus_realize_and_unref(SYS_BUS_DEVICE(iic), &error_fatal);
        sysbus_mmio_map(SYS_BUS_DEVICE(iic), 0, APPLE_A5_IIC_BASES[i]);
    }

    /* 7 个 UART，只有 UART0 接 -serial 后端 */''', 1)
    open(p, 'w').write(s)
    print('patched machine (3 i2c)')
PY

cd build
make -j"$(nproc)" > /tmp/qb17.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb17.log; exit 1; }
echo "build OK"
