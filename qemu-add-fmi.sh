#!/bin/bash
# 最小 NAND 控制器模型（h2fmi 寄存器骨架）+ 4 个实例挂载
# 先只做"能被访问、能报版本、能被观察"，寄存器语义按 trace 逐步补。
set -e
cd "$HOME/qemu-8.2.0"

cat > hw/misc/apple_a5_fmi.c <<'EOF'
/*
 * Apple A5 / S5L8940X h2fmi NAND controller — skeleton.
 *
 * 寄存器布局来自 iBoot 源码 drivers/apple/h2fmi/H2fmi_8940regs.h：
 *   FMI  0x00000  FMI_CONFIG/CONTROL/STATUS/DATA_BUF/HW_VERSION/DATA_SIZE ...
 *   FMC  0x40000  FMC_ON/CMD/ADDR0..2/DATANUM/STATUS/NAND_STATUS ...
 *   ECC  0x80000
 *   CMD  0xC0000
 *
 * 目前：寄存器文件 + 访问日志 + 关键只读值（版本/尺寸/状态）；
 * 页面读写和 NAND ID 之后按 trace 补。
 */
#include "qemu/osdep.h"
#include "qemu/log.h"
#include "hw/irq.h"
#include "hw/sysbus.h"

#define TYPE_APPLE_A5_FMI "apple-a5-fmi"
OBJECT_DECLARE_SIMPLE_TYPE(AppleA5FMIState, APPLE_A5_FMI)

#define FMI_REG_SIZE 0x100000
#define FMI_WORDS    (FMI_REG_SIZE / 4)

/* FMI 区 */
#define R_FMI_CONFIG      0x00000
#define R_FMI_CONTROL     0x00004
#define R_FMI_STATUS      0x00008
#define R_FMI_INT_PEND    0x0000C
#define R_FMI_INT_EN      0x00010
#define R_FMI_DATA_BUF    0x00014
#define R_FMI_META_FIFO   0x00018
#define R_FMI_HW_VERSION  0x00030
#define R_FMI_DATA_SIZE   0x00034
#define R_FMI_RAW_PAGE    0x00038
#define R_FMI_BUF0        0x01000

/* FMC 区 */
#define R_FMC_BASE        0x40000
#define R_FMC_ON          (R_FMC_BASE + 0x00)
#define R_FMC_VER         (R_FMC_BASE + 0x04)
#define R_FMC_IF_CTRL     (R_FMC_BASE + 0x08)
#define R_FMC_CE_CTRL     (R_FMC_BASE + 0x0C)
#define R_FMC_RW_CTRL     (R_FMC_BASE + 0x10)
#define R_FMC_CMD         (R_FMC_BASE + 0x14)
#define R_FMC_ADDR0       (R_FMC_BASE + 0x18)
#define R_FMC_ADDR1       (R_FMC_BASE + 0x1C)
#define R_FMC_ADDRNUM     (R_FMC_BASE + 0x20)
#define R_FMC_DATANUM     (R_FMC_BASE + 0x24)
#define R_FMC_STATUS      (R_FMC_BASE + 0x44)
#define R_FMC_NAND_STATUS (R_FMC_BASE + 0x48)

/* ECC / CMD 区 */
#define R_ECC_BASE        0x80000
#define R_CMD_BASE        0xC0000

struct AppleA5FMIState {
    SysBusDevice parent_obj;
    MemoryRegion iomem;
    qemu_irq irq;

    uint32_t regs[FMI_WORDS];
    uint32_t cmd_count;
};

static uint32_t fmi_read_reg(AppleA5FMIState *s, hwaddr off)
{
    switch (off) {
    case R_FMI_HW_VERSION:
        return 0x00030001u;           /* FMI_VERSION 3 / minor 1 */
    case R_FMI_DATA_SIZE:
        return 0x00000200u;           /* 512 B 数据区 */
    case R_FMI_RAW_PAGE:
        return 0x00000840u;           /* 2112 B 原始页（2048+64） */
    case R_FMI_STATUS:
        return 0x00000001u;           /* ready / idle */
    case R_FMC_VER:
        return 0x00000001u;
    case R_FMC_STATUS:
        return 0x00000001u;           /* 命令完成 */
    case R_FMC_NAND_STATUS:
        return 0x00000040u;           /* ready busy 位 */
    default:
        return s->regs[off >> 2];
    }
}

static void fmi_write_reg(AppleA5FMIState *s, hwaddr off, uint32_t val)
{
    switch (off) {
    case R_FMC_CMD:
        s->cmd_count++;
        qemu_log_mask(LOG_UNIMP, "a5-fmi: CMD 0x%02x (addr0=0x%08x datanum=0x%08x)\n",
                      val & 0xff, s->regs[R_FMC_ADDR0 >> 2],
                      s->regs[R_FMC_DATANUM >> 2]);
        s->regs[off >> 2] = val;
        s->regs[R_FMC_STATUS >> 2] = 1;   /* 立刻完成 */
        return;
    default:
        s->regs[off >> 2] = val;
        return;
    }
}

static uint64_t fmi_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5FMIState *s = APPLE_A5_FMI(opaque);
    uint32_t v = fmi_read_reg(s, off);

    if (off >= R_FMI_BUF0) {
        return 0;                     /* 数据缓冲区先返回 0 */
    }
    qemu_log_mask(LOG_UNIMP, "a5-fmi: read  0x%05" HWADDR_PRIx " -> 0x%08x\n", off, v);
    return v;
}

static void fmi_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    AppleA5FMIState *s = APPLE_A5_FMI(opaque);

    if (off >= R_FMI_BUF0) {
        return;
    }
    qemu_log_mask(LOG_UNIMP, "a5-fmi: write 0x%05" HWADDR_PRIx " = 0x%08x\n",
                  off, (uint32_t)val);
    fmi_write_reg(s, off, (uint32_t)val);
}

static const MemoryRegionOps fmi_ops = {
    .read = fmi_read,
    .write = fmi_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 4,
    .valid.max_access_size = 4,
};

static void fmi_realize(DeviceState *dev, Error **errp)
{
    AppleA5FMIState *s = APPLE_A5_FMI(dev);
    SysBusDevice *sbd = SYS_BUS_DEVICE(dev);

    memory_region_init_io(&s->iomem, OBJECT(dev), &fmi_ops, s,
                          TYPE_APPLE_A5_FMI, FMI_REG_SIZE);
    sysbus_init_mmio(sbd, &s->iomem);
    sysbus_init_irq(sbd, &s->irq);
}

static void fmi_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    dc->realize = fmi_realize;
    dc->desc = "Apple A5 h2fmi NAND (skeleton)";
}

static const TypeInfo fmi_info = {
    .name = TYPE_APPLE_A5_FMI,
    .parent = TYPE_SYS_BUS_DEVICE,
    .instance_size = sizeof(AppleA5FMIState),
    .class_init = fmi_class_init,
};
static void fmi_register_types(void)
{
    type_register_static(&fmi_info);
}
type_init(fmi_register_types)
EOF

python3 - <<'PY'
p = 'hw/misc/Kconfig'
s = open(p).read()
if 'APPLE_A5_FMI' not in s:
    s += '\nconfig APPLE_A5_FMI\n    bool\n'
    open(p, 'w').write(s)

p = 'hw/misc/meson.build'
s = open(p).read()
if 'apple_a5_fmi.c' not in s:
    s += "\nsystem_ss.add(when: 'CONFIG_APPLE_A5_FMI', if_true: files('apple_a5_fmi.c'))\n"
    open(p, 'w').write(s)

p = 'hw/arm/Kconfig'
s = open(p).read()
if 'select APPLE_A5_FMI' not in s:
    s = s.replace('    select APPLE_A5_IIC', '    select APPLE_A5_IIC\n    select APPLE_A5_FMI')
    open(p, 'w').write(s)

p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'A5_FMI_BASES' not in s:
    s = s.replace('static const hwaddr APPLE_A5_IIC_BASES[3]',
'''/* 源码 hwregbase.h:28-31：FMI0..FMI3 = 0x31200000 + n*0x100000 */
static const hwaddr A5_FMI_BASES[4] = { 0x31200000, 0x31300000, 0x31400000, 0x31500000 };

static const hwaddr APPLE_A5_IIC_BASES[3]''', 1)
    s = s.replace('''    /* 3 个 I2C */''',
'''    /* 4 个 NAND 控制器（h2fmi） */
    for (i = 0; i < 4; i++) {
        DeviceState *fmi = qdev_new("apple-a5-fmi");
        sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);
        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0, A5_FMI_BASES[i]);
    }

    /* 3 个 I2C */''', 1)
    open(p, 'w').write(s)
    print('wired 4 FMI instances')
PY

cd build
make -j"$(nproc)" > /tmp/qb34.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb34.log; exit 1; }
echo "build OK"
