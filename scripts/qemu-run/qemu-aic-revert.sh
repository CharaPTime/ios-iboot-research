#!/bin/bash
# 回退 AIC TMR_CNT 的自由运行改动（它改变了时序，导致流程分叉）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
new = '''    case AIC_TMR_CNT: {
        /* 自由运行计数：按虚拟时钟以 24MHz 递增 */
        uint64_t ns = qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL);
        return (uint32_t)((ns * AIC_TMR_HZ) / 1000000000ULL);
    }'''
old = '''    case AIC_TMR_CNT:
        return s->tmr_cnt;'''
assert new in s, 'freerun anchor'
s = s.replace(new, old, 1)
open(p, 'w').write(s)
print('AIC: TMR_CNT reverted to configured value')
PY
cd build
make -j"$(nproc)" > /tmp/qb70.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb70.log; exit 1; }
echo build OK
