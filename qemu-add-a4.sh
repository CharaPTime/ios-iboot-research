#!/bin/bash
# 新增一台 A4（s5l8930）机器，用于跑 FreeiBoot
set -e
cd "$HOME/qemu-8.2.0"

cat > hw/arm/apple_a4.c <<'EOF'
/*
 * Apple A4 / s5l8930 (iPad 1, iPhone 4) — 最小机器，用于跑 FreeiBoot。
 *
 * 地址来自 FreeiBoot 的 plat-a4/includes/hardware：
 *   UART    0x82500000 (+i*0x100000)
 *   PMGR    0xBF100000   TIMER 0xBF100000
 *   VIC0-3  0xBF200000..0xBF230000
 *   CHIPID  0xBF500000
 *   RAM     0x40000000 起
 *   FreeiBoot 加载到 0x0（异常向量区）
 */
#include "qemu/osdep.h"
#include "qapi/error.h"
#include "hw/arm/boot.h"
#include "hw/boards.h"
#include "hw/qdev-properties.h"
#include "hw/sysbus.h"
#include "hw/char/serial.h"
#include "qemu/error-report.h"
#include "sysemu/sysemu.h"
#include "net/net.h"
#include "exec/address-spaces.h"
#include "cpu.h"

#define A4_RAM_BASE     0x40000000ull
#define A4_RAM_SIZE     (256ull * 1024 * 1024)
#define A4_LOW_BASE     0x00000000ull
#define A4_LOW_SIZE     (1ull * 1024 * 1024)
#define A4_UART_BASE    0x82500000ull
#define A4_PMGR_BASE    0xBF100000ull
#define A4_CHIPID_BASE  0xBF500000ull
#define A4_VIC_BASE     0xBF200000ull

/* 未实现的 MMIO：读 0、写忽略 */
static uint64_t a4_unimp_read(void *opaque, hwaddr off, unsigned size) { return 0; }
static void a4_unimp_write(void *opaque, hwaddr off, uint64_t v, unsigned size) { }

static const MemoryRegionOps a4_unimp_ops = {
    .read = a4_unimp_read,
    .write = a4_unimp_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 1,
    .valid.max_access_size = 8,
};

static void apple_a4_init(MachineState *machine)
{
    MemoryRegion *sysmem = get_system_memory();
    MemoryRegion *ram, *low, *unimp;
    DeviceState *uart;

    /* 低 1 MiB：FreeiBoot 的向量表与加载地址 */
    low = g_new(MemoryRegion, 1);
    memory_region_init_ram(low, NULL, "a4.low", A4_LOW_SIZE, &error_fatal);
    memory_region_add_subregion(sysmem, A4_LOW_BASE, low);

    /* 主存 */
    ram = g_new(MemoryRegion, 1);
    memory_region_init_ram(ram, NULL, "a4.ram", A4_RAM_SIZE, &error_fatal);
    memory_region_add_subregion(sysmem, A4_RAM_BASE, ram);

    /* 视频/外设空洞 */
    unimp = g_new(MemoryRegion, 1);
    memory_region_init_io(unimp, NULL, &a4_unimp_ops, NULL, "a4.unimp", 0x40000000);
    memory_region_add_subregion(sysmem, 0x80000000ull, unimp);

    /* UART0 */
    uart = qdev_new("apple-a5-uart");
    qdev_prop_set_bit(uart, "console", true);
    sysbus_realize_and_unref(SYS_BUS_DEVICE(uart), &error_fatal);
    sysbus_mmio_map(SYS_BUS_DEVICE(uart), 0, A4_UART_BASE);

    /* CPU */
    if (!machine->cpu_type) {
        machine->cpu_type = ARM_CPU_TYPE_NAME("cortex-a8");
    }
    if (machine->ram_size == 0) {
        machine->ram_size = A4_RAM_SIZE;
    }
    arm_load_kernel(ARM_CPU(first_cpu), machine, &(struct arm_boot_info){0});
}

static void apple_a4_machine_init(MachineClass *mc)
{
    mc->desc = "Apple A4 (s5l8930) minimal";
    mc->init = apple_a4_init;
    mc->max_cpus = 1;
    mc->default_cpu_type = ARM_CPU_TYPE_NAME("cortex-a8");
    mc->default_ram_size = A4_RAM_SIZE;
}

DEFINE_MACHINE("ipad1", apple_a4_machine_init)
EOF

python3 - <<'PY'
p = 'hw/arm/meson.build'
s = open(p).read()
anchor = "arm_ss.add(when: 'CONFIG_APPLE_A5', if_true: files('apple_a5.c'))"
if 'apple_a4.c' not in s:
    s = s.replace(anchor, anchor + "\narm_ss.add(when: 'CONFIG_APPLE_A5', if_true: files('apple_a4.c'))", 1)
    open(p, 'w').write(s)
    print('meson: apple_a4.c added')
PY
cd build
make -j"$(nproc)" > /tmp/qb73.log 2>&1 || { echo build FAILED; grep -m10 -E 'error:' /tmp/qb73.log; exit 1; }
echo build OK
