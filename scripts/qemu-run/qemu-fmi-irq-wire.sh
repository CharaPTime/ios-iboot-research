#!/bin/bash
# 让 FMI 能拉中断线，并给机器加 fmi-irq 属性（默认 0=不接）
set -e
cd "$HOME/qemu-8.2.0"

python3 - <<'PY'
# 1) FMI：置位 INT_PEND 后拉高 IRQ，清除后拉低
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()
old = '''        if (val & 0x1u) {              /* START_BIT */
            s->int_pend |= (0x1u << 1); /* LAST_FMC_DONE */
        }
        return;'''
new = '''        if (val & 0x1u) {              /* START_BIT */
            s->int_pend |= (0x1u << 1); /* LAST_FMC_DONE */
            if (s->int_pend & s->regs[R_FMI_INT_EN >> 2]) {
                qemu_irq_raise(s->irq);
            }
        }
        return;'''
assert old in s, 'fmi raise anchor'
s = s.replace(old, new, 1)

old2 = '''    case R_FMI_INT_PEND:
        s->int_pend &= ~val;            /* 写 1 清除 */
        return;'''
new2 = '''    case R_FMI_INT_PEND:
        s->int_pend &= ~val;            /* 写 1 清除 */
        if ((s->int_pend & s->regs[R_FMI_INT_EN >> 2]) == 0) {
            qemu_irq_lower(s->irq);
        }
        return;'''
assert old2 in s, 'fmi lower anchor'
s = s.replace(old2, new2, 1)
open(p, 'w').write(s)
print('FMI: irq raise/lower added')

# 2) 机器：fmi-irq 属性 + 连接
p2 = 'hw/arm/apple_a5.c'
s2 = open(p2).read()
if 'fmi_irq' not in s2:
    anchor = '#define A5_UART0_IRQ    21'
    assert anchor in s2
    s2 = s2.replace(anchor, anchor + '\nstatic uint32_t g_fmi_irq;   /* -global apple-a5.fmi-irq=N */', 1)

    old_f = '''        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0,
                        g_soc_a6x ? A5_FMI_BASES_6[i] : A5_FMI_BASES_43[i]);'''
    new_f = old_f + '''
        if (g_fmi_irq) {
            sysbus_connect_irq(SYS_BUS_DEVICE(fmi), 0,
                               qdev_get_gpio_in(aic, g_fmi_irq));
        }'''
    assert old_f in s2, 'fmi map anchor'
    s2 = s2.replace(old_f, new_f, 1)

    # 属性表
    old_props = '''static Property apple_a5_props[] = {'''
    assert old_props in s2, 'props anchor'
    s2 = s2.replace(old_props,
                    '''static Property apple_a5_props[] = {
    DEFINE_PROP_UINT32("fmi-irq", AppleA5MachineState, unused_fmi_irq, 0),''', 1)
    open(p2, 'w').write(s2)
    print('machine: fmi-irq prop added (needs state field)')
PY
echo "--- 检查是否需要补结构体字段 ---"
grep -n "unused_fmi_irq" hw/arm/apple_a5.c | head
