#!/bin/bash
# 再试一次"自由运行 TMR_CNT"（这次配 RSA+debug 补丁的镜像）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
old = '''    case AIC_TMR_CNT:
        return s->tmr_cnt;'''
new = '''    case AIC_TMR_CNT: {
        uint64_t ns = qemu_clock_get_ns(QEMU_CLOCK_VIRTUAL);
        return (uint32_t)((ns * AIC_TMR_HZ) / 1000000000ULL);
    }'''
assert old in s, 'tmr anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('AIC: TMR_CNT free-running (retry)')
PY
cd build
make -j"$(nproc)" > /tmp/qb84.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb84.log; exit 1; }
echo build OK
