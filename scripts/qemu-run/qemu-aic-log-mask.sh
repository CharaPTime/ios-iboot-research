#!/bin/bash
# 在 AIC 里记录：哪些中断源被 unmask（写 MASK_CLR）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()

old = '''    if (off >= AIC_EIR_MASK_CLR && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_CLR) / 4;'''
new = '''    if (off >= AIC_EIR_MASK_CLR && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_CLR) / 4;
        {
            int b;
            for (b = 0; b < 32; b++) {
                if (v & (1u << b)) {
                    qemu_log_mask(LOG_UNIMP, "a5-aic: UNMASK src %d\\n", n * 32 + b);
                }
            }
        }'''
assert old in s, 'mask_clr anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('AIC: UNMASK logging added')
PY
cd build
make -j"$(nproc)" > /tmp/qb65.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb65.log; exit 1; }
echo build OK
