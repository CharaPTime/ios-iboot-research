#!/bin/bash
# 让 catch-all 在 0x3F200020 / 0x3F200028 返回递增计数器（iBoot 在轮询它），
# 看 iBoot 能否走出等待循环、走到下一步。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'a5_tick' in s:
    print('already patched'); raise SystemExit

old = '''static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-unimp: read  %08" HWADDR_PRIx " size %u\\n",
                  off, size);
    return 0;
}'''
new = '''/* [a5_tick] 0x3F200020 / 0x3F200028 是 iBoot 启动时轮询的计数器；
 * 返回虚拟时钟推导的递增值，让它能走出等待循环。 */
static uint64_t a5_tick(hwaddr off)
{
    int64_t ns = qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL);
    uint64_t ticks = (uint64_t)(ns / 1000);   /* 1 tick = 1us，量级够用 */
    if (off == 0x3F200020) {
        return ticks & 0xffffffffu;
    }
    if (off == 0x3F200028) {
        return (ticks >> 32) & 0xffffffffu;
    }
    return 0;
}

static uint64_t a5_unimp_read(void *opaque, hwaddr off, unsigned size)
{
    uint64_t v = 0;
    if (off == 0x3F200020 || off == 0x3F200028) {
        v = a5_tick(off);
    }
    qemu_log_mask(LOG_UNIMP, "a5-unimp: read  %08" HWADDR_PRIx " size %u -> %08" PRIx64 "\\n",
                  off, size, v);
    return v;
}'''
assert old in s, 'pattern not found'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('patched timer stub')
PY
cd build
make -j"$(nproc)" > /tmp/qb8.log 2>&1 || { echo "build FAILED"; grep -m6 -E 'error:|Error [0-9]' /tmp/qb8.log; exit 1; }
echo "build OK"
