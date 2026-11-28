#!/bin/bash
# CPU_CLK_CFG(PMGR+0x38) 的低 5 位是分频字段，读回 0 会导致除零。
# 给 PLL/时钟寄存器一组"像真机"的值：PLL 已使能且锁定、CPU 时钟配置非零。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'a5_pmgr_clock_read' not in s:
    s = s.replace('static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)',
'''/* PMGR 时钟/PLL 寄存器：真机上由 ROM/LLB 配好，这里给一组合理值，
 * 否则 iBoot 的 clocks_get_frequency() 会拿 0 当除数（__udivdi3 除零）。 */
static uint64_t a5_pmgr_clock_read(hwaddr r)
{
    switch (r) {
    case 0x00: case 0x08: case 0x10: case 0x18: case 0x20: case 0x28:
        /* PLLx_CTL：ENABLE(31) | REAL_LOCK(29) | 一个合理的倍频字段 */
        return 0xA0000000u | 0x00000032u;
    case 0x04: case 0x0C: case 0x14: case 0x1C: case 0x24: case 0x2C:
        return 0x00000000u;             /* PLLx_PARAM */
    case 0x34:
        return 0x00000001u;             /* DOUBLER_CTL */
    case 0x38:
        return 0x00000001u;             /* CPU_CLK_CFG：低 5 位非零 */
    default:
        return 0;
    }
}

static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)''', 1)
    s = s.replace('''    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3f10[(off - 0x3F100000ULL) >> 2];
    }''', '''    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + 0x40) {
        v = a5_pmgr_clock_read(off - 0x3F100000ULL);
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3f10[(off - 0x3F100000ULL) >> 2];
    }''', 1)
    open(p, 'w').write(s)
    print('patched PMGR clock registers')
PY
cd build
make -j"$(nproc)" > /tmp/qb26.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb26.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/clk-serial.txt" \
  -d unimp,in_asm -D "$ART/clk.log" 2> "$ART/clk-err.txt" || true
echo "串口: $(stat -c%s "$ART/clk-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/clk-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/clk.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/clk.log" | tail -8
