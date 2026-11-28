#!/bin/bash
# 回到"EIR 只记录不产生中断"的行为（上一版 12,332 行的状态），保留寄存器可读
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()

# 1) 复位状态回到全解除 + IEN 打开
old = '''    /* 复位状态：外部源全部掩码，全局中断未使能（等 iBoot 自己打开） */
    for (int i = 0; i < AIC_NUM_WORDS; i++) {
        s->mask[i] = 0xffffffffu;
    }
    s->glb_cfg = 0;'''
new = '''    s->glb_cfg = AIC_GLBCFG_IEN;'''
assert old in s
s = s.replace(old, new, 1)

# 2) SW_SET / SW_CLR / MASK_SET / MASK_CLR 只记录，不影响中断
for name, base in (('AIC_EIR_SW_SET', 'SW_SET'), ('AIC_EIR_SW_CLR', 'SW_CLR'),
                   ('AIC_EIR_MASK_SET', 'MASK_SET'), ('AIC_EIR_MASK_CLR', 'MASK_CLR')):
    pass

old_block = '''    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_SW_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_SET) / 4;
        s->pending[n] |= v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_SW_CLR && off < AIC_EIR_SW_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_CLR) / 4;
        s->pending[n] &= ~v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_SET && off < AIC_EIR_MASK_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_SET) / 4;
        s->mask[n] |= v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_CLR && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_CLR) / 4;
        s->mask[n] &= ~v;
        aic_update(s);
        return;
    }'''
new_block = '''    /* EIR 掩码/软件置起：只记录（真机语义尚未完全对齐），不产生中断 */
    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        s->regs[off >> 2] = v;
        return;
    }'''
assert old_block in s, 'EIR write block not found'
s = s.replace(old_block, new_block, 1)
open(p, 'w').write(s)
print('EIR writes are now record-only')
PY
cd build
make -j"$(nproc)" > /tmp/qb47.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb47.log; exit 1; }
echo "build OK"
