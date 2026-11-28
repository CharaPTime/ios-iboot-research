#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()

old = '''    /* EIR 掩码/软件置起：只记录（真机语义尚未完全对齐），不产生中断 */
    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        s->regs[off >> 2] = v;
        return;
    }'''
new = '''    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_SW_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_SET) / 4;
        s->pending[n] |= v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_SW_CLR && off < AIC_EIR_SW_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_CLR) / 4;
        s->pending[n] &= ~v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_SET && off < AIC_EIR_MASK_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_SET) / 4;
        s->mask[n] |= v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_CLR && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_CLR) / 4;
        s->mask[n] &= ~v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }'''
assert old in s, 'record-only block not found'
s = s.replace(old, new, 1)

old_i = '''    s->glb_cfg = AIC_GLBCFG_IEN;'''
new_i = '''    for (int i = 0; i < AIC_NUM_WORDS; i++) {
        s->mask[i] = 0xffffffffu;   /* 复位：外部源全掩码 */
    }
    s->glb_cfg = 0;                 /* 复位：全局中断关闭，等 iBoot 打开 */'''
assert s.count(old_i) == 1, f'glb_cfg init count={s.count(old_i)}'
s = s.replace(old_i, new_i, 1)
open(p, 'w').write(s)
print('AIC: EIR real + masked reset applied')
PY
cd build
make -j"$(nproc)" > /tmp/qb50.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb50.log; exit 1; }
echo "build OK"
