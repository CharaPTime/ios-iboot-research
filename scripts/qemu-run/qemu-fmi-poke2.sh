#!/bin/bash
# 关键：等待的标志就是 0x9FF39E6C（ctx0+0x4c）。在 FMI 初始化写入时直接置位。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

old = '''        if (val & 0x1u) {              /* START_BIT */
            s->int_pend |= (0x1u << 1); /* LAST_FMC_DONE */
            if (s->int_pend & s->regs[R_FMI_INT_EN >> 2]) {
                qemu_irq_raise(s->irq);
            }
        }
        return;'''
new = '''        if (val & 0x1u) {              /* START_BIT */
            s->int_pend |= (0x1u << 1); /* LAST_FMC_DONE */
            if (s->int_pend & s->regs[R_FMI_INT_EN >> 2]) {
                qemu_irq_raise(s->irq);
            }
        }
        /* 直接置位驱动的"完成"标志（ctx[0..3] + 0x4C），等价于 ISR 跑过 */
        {
            uint32_t one = 1;
            int ce;
            for (ce = 0; ce < 4; ce++) {
                address_space_write(&address_space_memory,
                                    0x9FF39E20ull + (uint64_t)ce * 0x54ull + 0x4Cull,
                                    MEMTXATTRS_UNSPECIFIED, &one, 4);
            }
        }
        return;'''
assert old in s, 'control anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('FMI: poke 0x9FF39E6C on CONTROL write')
PY
cd build
make -j"$(nproc)" > /tmp/qb68.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb68.log; exit 1; }
echo build OK
