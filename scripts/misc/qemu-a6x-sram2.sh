#!/bin/bash
# SRAM 必须加在 catch-all 之后（否则被 0-0x80000000 的 catch-all 遮住）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

block = '''
    if (g_soc_a6x) {
        /* A6X：DRAM 下方 2 MiB 的 SRAM/内部缓冲（iBoot 会往 0x7FE4xxxx 写） */
        MemoryRegion *sram = g_new(MemoryRegion, 1);
        memory_region_init_ram(sram, NULL, "a6x.sram", 0x200000, &error_fatal);
        memory_region_add_subregion(sysmem, 0x7FE00000, sram);
    }
'''
assert block in s, 'sram block not found'
s = s.replace(block, '', 1)

anchor = '''    memory_region_add_subregion(sysmem, A5_PERIPH_BASE, unimp);'''
assert anchor in s
new_block = anchor + '''

    if (g_soc_a6x) {
        /* A6X：DRAM 下方 2 MiB 的 SRAM/内部缓冲（必须在 catch-all 之后添加） */
        MemoryRegion *sram = g_new(MemoryRegion, 1);
        memory_region_init_ram(sram, NULL, "a6x.sram", 0x200000, &error_fatal);
        memory_region_add_subregion(sysmem, 0x7FE00000, sram);
    }'''
s = s.replace(anchor, new_block, 1)
open(p, 'w').write(s)
print('SRAM moved after catch-all')
PY
cd build
make -j"$(nproc)" > /tmp/qb52.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb52.log; exit 1; }
echo "build OK"

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_x.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/x3-serial.txt" \
  -d unimp -D "$ART/x3.log" 2> "$ART/x3-err.txt" || true
echo "串口: $(stat -c%s "$ART/x3-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/x3-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/x3.log" 2>/dev/null)"
echo "== 尾部 =="
tail -6 "$ART/x3.log" 2>/dev/null
