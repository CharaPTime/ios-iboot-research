#!/bin/bash
# 给 a6x 补一块 0x7FE00000 的 SRAM（2 MiB，紧贴 DRAM 下方）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'a6x.sram' not in s:
    anchor = '''    memory_region_init_ram(ram, NULL, "a5.ram.0", machine->ram_size, &error_fatal);
    memory_region_add_subregion(sysmem, A5_RAM_BASE, ram);'''
    assert anchor in s, 'ram anchor missing'
    add = anchor + '''

    if (g_soc_a6x) {
        /* A6X：DRAM 下方 2 MiB 的 SRAM/内部缓冲（iBoot 会往 0x7FE4xxxx 写） */
        MemoryRegion *sram = g_new(MemoryRegion, 1);
        memory_region_init_ram(sram, NULL, "a6x.sram", 0x200000, &error_fatal);
        memory_region_add_subregion(sysmem, 0x7FE00000, sram);
    }'''
    s = s.replace(anchor, add, 1)
    open(p, 'w').write(s)
    print('added a6x SRAM @0x7FE00000 (2 MiB)')
PY
cd build
make -j"$(nproc)" > /tmp/qb51.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb51.log; exit 1; }
echo "build OK"

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_x.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/x2-serial.txt" \
  -d unimp -D "$ART/x2.log" 2> "$ART/x2-err.txt" || true

echo "串口: $(stat -c%s "$ART/x2-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/x2-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/x2.log" 2>/dev/null)"
echo "== 访问最多 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/x2.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -8
echo "== 尾部 =="
tail -6 "$ART/x2.log" 2>/dev/null
