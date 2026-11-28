#!/bin/bash
# 按源码 pmgr.c 的公式与参数给出自洽的 PLL 值：
#   freq = 2 * OSC(24MHz) * M / P / (1<<S)
#   CTL 编码：ENABLE(31) | REAL_LOCK(29) | LOAD(27) | P<<14 | M<<3 | S
#   PLL0: P=6  M=250 S=1 -> 1000 MHz
#   PLL1: P=12 M=425 S=1 ->  850 MHz
#   PLL2: P=14 M=311 S=1 ->  533 MHz
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old_start = s.index('static uint64_t a5_pmgr_clock_read(hwaddr r)')
old_end = s.index('\n}\n', old_start) + 3
new = '''static uint64_t a5_pmgr_clock_read(hwaddr r)
{
    /* 按 platform/s5l8940x/pmgr/pmgr.c 的参数与编码算出来的自洽值 */
    switch (r) {
    case 0x00: return 0xA80187D1u;   /* PLL0_CTL: P=6  M=250 S=1 -> 1000 MHz */
    case 0x08: return 0xA8030D49u;   /* PLL1_CTL: P=12 M=425 S=1 ->  850 MHz */
    case 0x10: return 0xA80389B9u;   /* PLL2_CTL: P=14 M=311 S=1 ->  533 MHz */
    case 0x18: return 0xA80389B9u;   /* PLL3 */
    case 0x20: return 0xA80389B9u;   /* PLL4 */
    case 0x28: return 0xE0000000u;   /* PLLUSB: ENABLE|EXT_BYPASS */
    case 0x04: case 0x0C: case 0x14: case 0x1C: case 0x24: case 0x2C:
        return 0x001A0960u;          /* PARAM: EXT_AFC(13) | LOCK_TIME(2400) */
    case 0x30: return 0xFFFFFFFFu;   /* PLL_GATES: 全开 */
    case 0x34: return 0xE0000000u;   /* DOUBLER: ENABLE|EXT_BYPASS */
    case 0x38: return 0x00000001u;   /* CPU_CLK_CFG: 分频字段非零 */
    default:   return 0;
    }
}
'''
s = s[:old_start] + new + s[old_end:]
open(p, 'w').write(s)
print('rewrote a5_pmgr_clock_read with computed PLL values')
PY
sed -n '/a5_pmgr_clock_read/,/^}/p' hw/arm/apple_a5.c | head -22
cd build
make -j"$(nproc)" > /tmp/qb29.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb29.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/pll-serial.txt" \
  -d unimp,in_asm -D "$ART/pll.log" 2> "$ART/pll-err.txt" || true
echo "串口: $(stat -c%s "$ART/pll-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/pll-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/pll.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/pll.log" | tail -8
