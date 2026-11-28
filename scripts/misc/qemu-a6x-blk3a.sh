#!/bin/bash
# 补 0x3A100000 区域（先做成可读写存储，观察 iBoot 的访问模式）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'a6x.blk3a' not in s:
    anchor = '''    if (g_soc_a6x) {
        /* A6X：DRAM 下方 2 MiB 的 SRAM/内部缓冲（必须在 catch-all 之后添加） */'''
    assert anchor in s, 'sram block not found'
    add = '''    if (g_soc_a6x) {
        /* 0x3A100000 一带：iBoot 会写，先做成可读写存储 */
        MemoryRegion *blk = g_new(MemoryRegion, 1);
        memory_region_init_ram(blk, NULL, "a6x.blk3a", 0x100000, &error_fatal);
        memory_region_add_subregion(sysmem, 0x3A100000, blk);
    }

''' + anchor
    s = s.replace(anchor, add, 1)
    open(p, 'w').write(s)
    print('added 0x3A100000 region (1 MiB)')
PY
cd build
make -j"$(nproc)" > /tmp/qb53.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb53.log; exit 1; }
echo "build OK"

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_x.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/x4-serial.txt" \
  -d unimp -D "$ART/x4.log" 2> "$ART/x4-err.txt" || true
echo "串口: $(stat -c%s "$ART/x4-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/x4-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/x4.log" 2>/dev/null)"
echo "== 访问最多 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/x4.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -8
echo "== 尾部 =="
tail -8 "$ART/x4.log" 2>/dev/null
