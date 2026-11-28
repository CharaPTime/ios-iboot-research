#!/bin/bash
# 给 A5 机器加 GPIO 寄存器文件（0x3FA00000, 4KB）
#   - 0x000-0x7FF / 0x800-0xBFF：读写回环
#   - 0xC4C：PINSTRAPS_VALID 返回 1
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'a5_gpio_read' not in s:
    anchor = '/* DSIM（0x39500000，MIPI DSI）：最小模型，读返回全 1 */
static uint64_t a5_dsim_read'
    assert anchor in s, 'dsim anchor'

    add = '''/* GPIO（0x3FA00000, 4 KiB）：寄存器文件 + PINSTRAPS_VALID */
static uint32_t g_gpio_regs[0x1000 / 4];

static uint64_t a5_gpio_read(void *opaque, hwaddr off, unsigned size)
{
    if (off == 0xC4Cu) {
        return 1;                       /* PINSTRAPS_VALID */
    }
    return g_gpio_regs[(off & 0xFFF) >> 2];
}

static void a5_gpio_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    g_gpio_regs[(off & 0xFFF) >> 2] = (uint32_t)val;
}

static const MemoryRegionOps a5_gpio_ops = {
    .read = a5_gpio_read,
    .write = a5_gpio_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 4,
    .valid.max_access_size = 4,
};

''' + anchor
    s = s.replace(anchor, add, 1)

    anchor2 = '''        memory_region_add_subregion(sysmem, 0x39500000, dsim);
    }'''
    assert anchor2 in s
    add2 = '''        memory_region_add_subregion(sysmem, 0x39500000, dsim);
    }
    {
        MemoryRegion *gpio = g_new(MemoryRegion, 1);
        memory_region_init_io(gpio, NULL, &a5_gpio_ops, NULL, "a5.gpio", 0x1000);
        memory_region_add_subregion(sysmem, 0x3FA00000ull, gpio);
    }'''
    s = s.replace(anchor2, add2, 1)
    open(p, 'w').write(s)
    print('GPIO model added at 0x3FA00000')
PY
cd build
make -j"$(nproc)" > /tmp/qb82.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb82.log; exit 1; }
echo build OK
