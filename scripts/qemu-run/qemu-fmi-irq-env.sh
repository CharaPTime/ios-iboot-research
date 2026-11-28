#!/bin/bash
# 用环境变量 A5_FMI_IRQ 指定 FMI 接到哪个 AIC 源，避免反复改代码
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

# 清理上次半成品
s = s.replace('static uint32_t g_fmi_irq;   /* -global apple-a5.fmi-irq=N */\n', '')
s = s.replace('''    DEFINE_PROP_UINT32("fmi-irq", AppleA5MachineState, unused_fmi_irq, 0),\n''', '')

if 'g_fmi_irq' not in s:
    anchor = '#define A5_UART0_IRQ    21'
    assert anchor in s
    s = s.replace(anchor,
                  anchor + '\nstatic uint32_t g_fmi_irq;   /* 由环境变量 A5_FMI_IRQ 设置 */', 1)

    old_f = '''        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0,
                        g_soc_a6x ? A5_FMI_BASES_6[i] : A5_FMI_BASES_43[i]);'''
    new_f = old_f + '''
        if (g_fmi_irq) {
            sysbus_connect_irq(SYS_BUS_DEVICE(fmi), 0,
                               qdev_get_gpio_in(aic, g_fmi_irq));
        }'''
    assert old_f in s, 'fmi map anchor'
    s = s.replace(old_f, new_f, 1)

    # 在机器 init 里读环境变量
    old_init = '''    aic = qdev_new("apple-a5-aic");'''
    new_init = '''    {
        const char *e = g_getenv("A5_FMI_IRQ");
        if (e) g_fmi_irq = (uint32_t)atoi(e);
    }
    aic = qdev_new("apple-a5-aic");'''
    assert old_init in s, 'aic init anchor'
    s = s.replace(old_init, new_init, 1)
    open(p, 'w').write(s)
    print('machine: A5_FMI_IRQ env var wired')
PY
cd build
make -j"$(nproc)" > /tmp/qb66.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb66.log; exit 1; }
echo build OK
