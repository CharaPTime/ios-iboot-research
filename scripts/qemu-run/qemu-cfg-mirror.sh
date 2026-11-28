#!/bin/bash
# 新 panic：__udivdi3 除零。调用者在 0x9ff09290 附近（时钟/PLL 配置），
# 除数是某个寄存器读出来的 0。先让 0x3FA00000 与 0x3F100000 两页变成"可读回"的寄存器文件。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'a5_cfg_mirror' not in s:
    s = s.replace('static uint32_t a5_pmgr_scratch[8] = { [0] = 0x10000000u };',
'''static uint32_t a5_pmgr_scratch[8] = { [0] = 0x10000000u };

/* 0x3FA00000（时钟/PLL 配置）和 0x3F100000（PMGR）两页做"读回自己写入值"的
 * 寄存器文件；iBoot 会拿其中某些字段做除数，读回 0 会触发 __udivdi3 除零 panic。 */
#define A5_CFG_PAGE_SIZE 0x10000
static uint32_t a5_cfg_3fa0[A5_CFG_PAGE_SIZE / 4];
static uint32_t a5_cfg_3f10[A5_CFG_PAGE_SIZE / 4];''', 1)
    s = s.replace('''    uint64_t v = 0;
    if (off >= A5_CHIPID_BASE''', '''    uint64_t v = 0;
    if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2];
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3f10[(off - 0x3F100000ULL) >> 2];
    }
    if (off >= A5_CHIPID_BASE''', 1)
    s = s.replace('''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{''', '''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2] = (uint32_t)val;
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        a5_cfg_3f10[(off - 0x3F100000ULL) >> 2] = (uint32_t)val;
    }''', 1)
    open(p, 'w').write(s)
    print('patched: 0x3FA00000 / 0x3F100000 register mirrors')
PY
cd build
make -j"$(nproc)" > /tmp/qb25.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb25.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/mirror-serial.txt" \
  -d unimp,in_asm -D "$ART/mirror.log" 2> "$ART/mirror-err.txt" || true
echo "串口: $(stat -c%s "$ART/mirror-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/mirror-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/mirror.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/mirror.log" | tail -8
