#!/bin/bash
# 给 ipad1 机器补：FMI(0x81200000/0x81300000)、CHIPID(0xBF500000)、PMGR+TIMER(0xBF100000)
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a4.c'
s = open(p).read()

# 1) 增加 PMGR/CHIPID 的读处理与设备
old_ops = '''static const MemoryRegionOps a4_unimp_ops = {'''
new_ops = '''/* PMGR / TIMER：PLL 返回固定值，计时器返回递增计数 */
static uint64_t a4_pmgr_read(void *opaque, hwaddr off, unsigned size)
{
    switch (off) {
    case 0x00: return 0xA80187D1u;   /* PLL0 */
    case 0x08: return 0xA8030D49u;   /* PLL1 */
    case 0x10: return 0xA80389B9u;   /* PLL2 */
    default: break;
    }
    /* 计时器区（0x8000+）：返回按虚拟时钟递增的值 */
    if (off >= 0x8000) {
        uint64_t ns = qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL);
        return (uint32_t)(ns / 1000);
    }
    return 0;
}

static void a4_pmgr_write(void *opaque, hwaddr off, uint64_t v, unsigned size) { }

static const MemoryRegionOps a4_pmgr_ops = {
    .read = a4_pmgr_read,
    .write = a4_pmgr_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 1,
    .valid.max_access_size = 8,
};

/* CHIPID：返回一个稳定的板级标识 */
static uint64_t a4_chipid_read(void *opaque, hwaddr off, unsigned size)
{
    switch (off) {
    case 0x00: return 0x00000000u;   /* FUSE0 */
    case 0x10: return 0x12345678u;   /* ECIDLO */
    case 0x14: return 0x00004400u;   /* ECIDHI */
    default:   return 0;
    }
}

static void a4_chipid_write(void *opaque, hwaddr off, uint64_t v, unsigned size) { }

static const MemoryRegionOps a4_chipid_ops = {
    .read = a4_chipid_read,
    .write = a4_chipid_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 1,
    .valid.max_access_size = 8,
};

static const MemoryRegionOps a4_unimp_ops = {'''
assert old_ops in s
s = s.replace(old_ops, new_ops, 1)

# 2) 在 init 里映射
old_map = '''    /* UART0 */'''
new_map = '''    /* PMGR + TIMER */
    {
        MemoryRegion *pmgr = g_new(MemoryRegion, 1);
        memory_region_init_io(pmgr, NULL, &a4_pmgr_ops, NULL, "a4.pmgr", 0x10000);
        memory_region_add_subregion(sysmem, A4_PMGR_BASE, pmgr);
    }
    /* CHIPID */
    {
        MemoryRegion *cid = g_new(MemoryRegion, 1);
        memory_region_init_io(cid, NULL, &a4_chipid_ops, NULL, "a4.chipid", 0x1000);
        memory_region_add_subregion(sysmem, A4_CHIPID_BASE, cid);
    }
    /* 两片 NAND 控制器 */
    {
        int i;
        static const hwaddr fmi_bases[2] = { 0x81200000ull, 0x81300000ull };
        for (i = 0; i < 2; i++) {
            DeviceState *fmi = qdev_new("apple-a5-fmi");
            qdev_prop_set_uint32(fmi, "version", 3);
            sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);
            sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0, fmi_bases[i]);
        }
    }

    /* UART0 */'''
assert old_map in s
s = s.replace(old_map, new_map, 1)

# 3) 头文件
if '#include "qemu/timer.h"' not in s:
    s = s.replace('#include "qemu/error-report.h"',
                  '#include "qemu/error-report.h"\n#include "qemu/timer.h"', 1)
open(p, 'w').write(s)
print('A4 machine: PMGR/CHIPID/FMI added')
PY
cd build
make -j"$(nproc)" > /tmp/qb77.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb77.log; exit 1; }
echo build OK
