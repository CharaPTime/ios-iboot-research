#!/bin/bash
# 给 DSIM（0x39500000，MIPI 显示接口）加一个"永远就绪"的最小模型：读返回全 1
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'a5_dsim_read' not in s:
    # 1) 加读写函数
    anchor = 'static const MemoryRegionOps a5_unimp_ops = {'
    assert anchor in s, 'unimp ops anchor missing'
    add = '''/* DSIM（0x39500000，MIPI DSI）：最小模型，读返回全 1（"就绪"） */
static uint64_t a5_dsim_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-dsim: read 0x%03" HWADDR_PRIx "\\n", off);
    return 0xffffffffu;
}

static void a5_dsim_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-dsim: write 0x%03" HWADDR_PRIx " = 0x%08"
                  PRIx64 "\\n", off, val);
}

static const MemoryRegionOps a5_dsim_ops = {
    .read = a5_dsim_read,
    .write = a5_dsim_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
    .valid.min_access_size = 4,
    .valid.max_access_size = 4,
};

''' + anchor
    s = s.replace(anchor, add, 1)

    # 2) 在 catch-all 之后映射
    anchor2 = '''    memory_region_add_subregion(sysmem, A5_PERIPH_BASE, unimp);'''
    assert anchor2 in s
    add2 = anchor2 + '''

    {
        /* DSIM：让显示初始化时的"就绪"轮询直接通过 */
        MemoryRegion *dsim = g_new(MemoryRegion, 1);
        memory_region_init_io(dsim, NULL, &a5_dsim_ops, NULL, "a5.dsim", 0x1000);
        memory_region_add_subregion(sysmem, 0x39500000, dsim);
    }'''
    s = s.replace(anchor2, add2, 1)
    open(p, 'w').write(s)
    print('DSIM stub added at 0x39500000')
PY
cd build
make -j"$(nproc)" > /tmp/qb54.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb54.log; exit 1; }
echo "build OK"
