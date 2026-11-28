#!/bin/bash
# SCRATCH0 的 bit2（memory-info 已初始化）被 iBoot 早期流程清掉了：
#   panic 现场 SCRATCH0 = 0x10000001（bit2=0），SCRATCH13 = 0x10000200（我们预置的 512MB 还在）
# 真机上 MIU 初始化完成后会重新置位；我们的"DRAM"没真初始化，所以让这一位在写时保持粘滞。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = '''    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2] = (uint32_t)val;'''
new = '''    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        uint32_t w = (uint32_t)val;
        if (off == A5_PMGR_BASE + A5_PMGR_SCRATCH) {
            /* bit2 = memory-info 已初始化：粘滞，保证后续 platform_get_memory_size 不会 panic */
            w |= (1u << 2);
        }
        a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2] = w;'''
assert old in s, 'write branch not found'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('SCRATCH0 bit2 made sticky')
PY
cd build
make -j"$(nproc)" > /tmp/qb33.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb33.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/mem2-serial.txt" \
  -d unimp,in_asm -D "$ART/mem2.log" 2> "$ART/mem2-err.txt" || true
echo "串口: $(stat -c%s "$ART/mem2-serial.txt" 2>/dev/null) bytes"; head -c 400 "$ART/mem2-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/mem2.log")"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/mem2.log" | tail -10
