#!/bin/bash
# AIC 的 TMR_CNT 应该是"自由运行的 24MHz 计数器"，我们之前返回的是配置值。
# 改成按虚拟时钟推进，这样 iBoot 的延时/轮询就能结束。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()

old = '''    case AIC_TMR_CNT:
        return s->tmr_cnt;'''
new = '''    case AIC_TMR_CNT: {
        /* 自由运行计数：按虚拟时钟以 24MHz 递增 */
        uint64_t ns = qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL);
        return (uint32_t)((ns * AIC_TMR_HZ) / 1000000000ULL);
    }'''
assert old in s, 'tmr_cnt anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('AIC: TMR_CNT now free-running')
PY
cd build
make -j"$(nproc)" > /tmp/qb67.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb67.log; exit 1; }
echo build OK
