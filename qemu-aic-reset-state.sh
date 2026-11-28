#!/bin/bash
# 更接近真机复位状态：外部中断源全部掩码、GLB_CFG.IEN 初始为 0
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
old = '''    s->tmr = timer_new_ns(QEMU_CLOCK_VIRTUAL, aic_tmr_expire, s);
    s->glb_cfg = AIC_GLBCFG_IEN;'''
new = '''    s->tmr = timer_new_ns(QEMU_CLOCK_VIRTUAL, aic_tmr_expire, s);
    /* 复位状态：外部源全部掩码，全局中断未使能（等 iBoot 自己打开） */
    for (int i = 0; i < AIC_NUM_WORDS; i++) {
        s->mask[i] = 0xffffffffu;
    }
    s->glb_cfg = 0;'''
assert old in s, 'realize tail not found'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('AIC reset state: all masked, IEN=0')
PY
cd build
make -j"$(nproc)" > /tmp/qb46.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb46.log; exit 1; }
echo "build OK"
