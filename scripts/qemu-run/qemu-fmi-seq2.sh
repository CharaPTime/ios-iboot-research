#!/bin/bash
# 4 条改动：CONTROL 的 ENABLE_SEQUENCER 也算启动；完成时置 SEQ_INT_PEND.SEQUENCER_SIGNAL
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

old = '''    case R_FMI_CONTROL:
        s->regs[off >> 2] = val;
        if (val & 0x1u) {              /* START_BIT */
            s->int_pend |= (0x1u << 1); /* LAST_FMC_DONE */
            if (s->int_pend & s->regs[R_FMI_INT_EN >> 2]) {
                qemu_irq_raise(s->irq);
            }
        }'''
new = '''    case R_FMI_CONTROL:
        s->regs[off >> 2] = val;
        if (val & ((0x1u << 0) | (0x1u << 8))) {  /* START_BIT 或 ENABLE_SEQUENCER */
            s->int_pend |= (0x1u << 1);           /* LAST_FMC_DONE */
            s->seq_int_pend |= 0x1u;              /* SEQUENCER_SIGNAL */
            if (s->int_pend & s->regs[R_FMI_INT_EN >> 2]) {
                qemu_irq_raise(s->irq);
            }
        }'''
assert old in s, 'control anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('control: ENABLE_SEQUENCER counts as start; SEQ_INT_PEND signalled')
PY
cd build
make -j"$(nproc)" > /tmp/qb81.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb81.log; exit 1; }
echo build OK
