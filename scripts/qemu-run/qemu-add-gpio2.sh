#!/bin/bash
# 给 A5 机器加 GPIO 寄存器文件（0x3FA00000, 4KB）——修正版
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'a5_gpio_read' not in s:
    anchor = 'static uint64_t a5_dsim_read(void *opaque, hwaddr off, unsigned size)'
    assert anchor in s, 'dsim anchor'

    add = (
"/* GPIO (0x3FA00000): register file + PINSTRAPS_VALID */\n"
"static uint32_t g_gpio_regs[0x1000 / 4];\n"
"\n"
"static uint64_t a5_gpio_read(void *opaque, hwaddr off, unsigned size)\n"
"{\n"
"    if (off == 0xC4Cu) {\n"
"        return 1;   /* PINSTRAPS_VALID */\n"
"    }\n"
"    return g_gpio_regs[(off & 0xFFF) >> 2];\n"
"}\n"
"\n"
"static void a5_gpio_write(void *opaque, hwaddr off, uint64_t val, unsigned size)\n"
"{\n"
"    g_gpio_regs[(off & 0xFFF) >> 2] = (uint32_t)val;\n"
"}\n"
"\n"
"static const MemoryRegionOps a5_gpio_ops = {\n"
"    .read = a5_gpio_read,\n"
"    .write = a5_gpio_write,\n"
"    .endianness = DEVICE_NATIVE_ENDIAN,\n"
"    .valid.min_access_size = 4,\n"
"    .valid.max_access_size = 4,\n"
"};\n"
"\n"
)
    s = s.replace(anchor, add + anchor, 1)

    anchor2 = '        memory_region_add_subregion(sysmem, 0x39500000, dsim);\n    }'
    assert anchor2 in s, 'dsim map anchor'
    add2 = (anchor2 + "\n"
"    {\n"
"        MemoryRegion *gpio = g_new(MemoryRegion, 1);\n"
"        memory_region_init_io(gpio, NULL, &a5_gpio_ops, NULL, \"a5.gpio\", 0x1000);\n"
"        memory_region_add_subregion(sysmem, 0x3FA00000ull, gpio);\n"
"    }")
    s = s.replace(anchor2, add2, 1)
    open(p, 'w').write(s)
    print('GPIO model added at 0x3FA00000')
else:
    print('already present')
PY
cd build
make -j"$(nproc)" > /tmp/qb83.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb83.log; exit 1; }
echo build OK
