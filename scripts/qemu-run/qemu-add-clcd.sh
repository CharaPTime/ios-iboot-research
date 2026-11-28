#!/bin/bash
# 加 CLCD（0x39200000，LCD 控制器）最小模型：读返回全 1（"就绪"）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'a5_clcd_read' not in s:
    anchor = 'static const MemoryRegionOps a5_dsim_ops = {'
    assert anchor in s
    add = '''/* CLCD（0x39200000，LCD 控制器）：最小模型，读返回全 1 */
static uint64_t a5_clcd_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-clcd: read 0x%03" HWADDR_PRIx "\\n", off);
    return 0xffffffffu;
}

static void a5_clcd_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-clcd: write 0x%03" HWADDR_PRIx " = 0x%08"
                  PRIx64 "\\n", off, val);
}

static const MemoryRegionOps a5_clcd_ops = {
    .read = a5_clcd_read,
    .write = a5_clcd_write,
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
        MemoryRegion *clcd = g_new(MemoryRegion, 1);
        memory_region_init_io(clcd, NULL, &a5_clcd_ops, NULL, "a5.clcd", 0x1000);
        memory_region_add_subregion(sysmem, 0x39200000, clcd);
    }'''
    s = s.replace(anchor2, add2, 1)
    open(p, 'w').write(s)
    print('CLCD stub added at 0x39200000')
PY
cd build
make -j"$(nproc)" > /tmp/qb60.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb60.log; exit 1; }
echo build OK

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/clcd-serial.txt" \
  -d unimp,in_asm -D "$ART/clcd.log" 2> "$ART/clcd-err.txt" || true

echo "串口: $(stat -c%s "$ART/clcd-serial.txt") bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/clcd.log")  CLCD: $(grep -c 'a5-clcd' "$ART/clcd.log")"
echo "== 最后 12 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/clcd.log" | tail -12
