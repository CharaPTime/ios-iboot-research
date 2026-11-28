#!/bin/bash
# platform_get_memory_size() 依赖：
#   PMGR_SCRATCH0 bit2 = kPlatformScratchFlagMemoryInfo
#   PMGR_SCRATCH13 = (vendor<<28) | size_in_MB
# 真机是 LLB/MIU 初始化后写进去的；我们跳过 LLB，所以预置成"512MB, vendor=1"。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = 'static uint32_t a5_pmgr_scratch[8] = { [0] = 0x10000000u };'
new = '''/* [0]  = SCRATCH0：高字节 epoch(0x10)，bit2 = memory-info 已初始化
 * [13] = SCRATCH13：(vendor<<28) | 容量(MB)  —— 这里给 512 MB、vendor=1 */
static uint32_t a5_pmgr_scratch[16] = {
    [0]  = 0x10000000u | (1u << 2),
    [13] = (1u << 28) | 512u,
};'''
assert old in s, 'seed line not found'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('seeded SCRATCH0/SCRATCH13')
PY
grep -n "a5_pmgr_scratch\[16\]" -A4 hw/arm/apple_a5.c | head -8
cd build
make -j"$(nproc)" > /tmp/qb31.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb31.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/mem-serial.txt" \
  -d unimp,in_asm -D "$ART/mem.log" 2> "$ART/mem-err.txt" || true
echo "串口: $(stat -c%s "$ART/mem-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/mem-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/mem.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/mem.log" | tail -8
