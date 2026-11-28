#!/bin/bash
# 读路径的分支顺序错了：0x3F100000 的整页镜像分支把 0x3F106000 的 SCRATCH 寄存器挡住了，
# 导致我们预置的 memory-info 标志读不到（platform_get_memory_size 仍然 panic）。
# 这次整体重写 read/write 两个函数，按地址优先级排好。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

def replace_func(src, header, new_body):
    i = src.index(header)
    j = src.index('\n}\n', i) + 3
    return src[:i] + new_body + src[j:]

read_new = '''static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)
{
    uint64_t v = 0;

    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        v = a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2];
    } else if (off >= 0x3F100000ULL && off < 0x3F100040ULL) {
        v = a5_pmgr_clock_read(off - 0x3F100000ULL);
    } else if (off >= 0x3F101000ULL && off < 0x3F102000ULL) {
        v = 0x000000FFu;      /* 时钟门控/power-state 的 ack 字段 */
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3f10[(off - 0x3F100000ULL) >> 2];
    } else if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        v = a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2];
    } else if (off >= A5_CHIPID_BASE && off < A5_CHIPID_BASE + 0x1000) {
        hwaddr r = off - A5_CHIPID_BASE;
        switch (r) {
        case 0x00: v = A5_FUSE0_VALUE; break;
        case 0x10: v = A5_ECIDLO_VALUE; break;
        case 0x14: v = A5_ECIDHI_VALUE; break;
        default:   v = 0; break;
        }
    }

    qemu_log_mask(LOG_UNIMP, "a5-unimp: read  %08" HWADDR_PRIx " size %u -> %08"
                  PRIx64 "\\n", off, size, v);
    return v;
}
'''

write_new = '''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    if (off >= A5_PMGR_BASE + A5_PMGR_SCRATCH &&
        off < A5_PMGR_BASE + A5_PMGR_SCRATCH + sizeof(a5_pmgr_scratch)) {
        a5_pmgr_scratch[(off - A5_PMGR_BASE - A5_PMGR_SCRATCH) >> 2] = (uint32_t)val;
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + 0x40) {
        /* 时钟/PLL 配置寄存器：真机可写，这里忽略 */
    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + A5_CFG_PAGE_SIZE) {
        a5_cfg_3f10[(off - 0x3F100000ULL) >> 2] = (uint32_t)val;
    } else if (off >= 0x3FA00000ULL && off < 0x3FA00000ULL + A5_CFG_PAGE_SIZE) {
        a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2] = (uint32_t)val;
    }

    qemu_log_mask(LOG_UNIMP, "a5-unimp: write %08" HWADDR_PRIx " = %08" PRIx64 "\\n",
                  off, val);
}
'''

s = replace_func(s, 'static uint64_t a5_unimp_read(void *opaque', read_new)
s = replace_func(s, 'static void a5_unimp_write(void *opaque', write_new)
open(p, 'w').write(s)
print('rewrote read/write with correct ordering')
PY
sed -n '/static uint64_t a5_unimp_read/,/^}/p' hw/arm/apple_a5.c | head -12
cd build
make -j"$(nproc)" > /tmp/qb32.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb32.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/order-serial.txt" \
  -d unimp,in_asm -D "$ART/order.log" 2> "$ART/order-err.txt" || true
echo "串口: $(stat -c%s "$ART/order-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/order-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/order.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/order.log" | tail -8
