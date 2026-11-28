#!/bin/bash
# 把 UART 模型映射到全部 7 个串口（源码 hwregbase.h: UART0..UART6 = 0x32500000..0x32B00000），
# 只有 UART0 接 -serial 后端。
set -e
cd "$HOME/qemu-8.2.0"

python3 - <<'PY'
# ---- UART 设备：加一个 console 属性，只有 console=true 的实例才绑定 chardev ----
p = 'hw/char/apple_a5_uart.c'
s = open(p).read()
if 'is_console' not in s:
    s = s.replace('''    uint8_t ier;
    uint8_t lcr;
};''', '''    uint8_t ier;
    uint8_t lcr;
    bool is_console;
};''', 1)
    s = s.replace('''    qemu_chr_fe_init(&s->chr, serial_hd(0), &error_abort);''',
'''    if (s->is_console && serial_hd(0)) {
        qemu_chr_fe_init(&s->chr, serial_hd(0), &error_abort);
    }''', 1)
    s = s.replace('''    dc->realize = uart_realize;
    dc->desc = "Apple A5 UART";''',
'''    dc->realize = uart_realize;
    dc->desc = "Apple A5 UART";
    device_class_set_props(dc, uart_props);''', 1)
    s = s.replace('''static const TypeInfo uart_info = {''',
'''static Property uart_props[] = {
    DEFINE_PROP_BOOL("console", AppleA5UartState, is_console, false),
    DEFINE_PROP_END_OF_LIST(),
};

static const TypeInfo uart_info = {''', 1)
    open(p, 'w').write(s)
    print('patched uart device (console property)')

# ---- 机器：7 个 UART ----
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'A5_UART_BASES' not in s:
    s = s.replace('#define A5_UART0_BASE   0x32500000ULL',
'''/* 源码 platform/s5l8940x/include/platform/soc/hwregbase.h:54-67
 * UART0..UART6 = 0x32500000 + n*0x100000，IRQ 21..27 */
static const hwaddr A5_UART_BASES[7] = {
    0x32500000, 0x32600000, 0x32700000, 0x32800000,
    0x32900000, 0x32A00000, 0x32B00000,
};''', 1)
    s = s.replace('''    /* console UART */
    uart = qdev_new("apple-a5-uart");
    sysbus_realize_and_unref(SYS_BUS_DEVICE(uart), &error_fatal);
    sysbus_mmio_map(SYS_BUS_DEVICE(uart), 0, A5_UART0_BASE);
    sysbus_connect_irq(SYS_BUS_DEVICE(uart), 0,
                       qdev_get_gpio_in(aic, A5_UART0_IRQ));''',
'''    /* 7 个 UART，只有 UART0 接 -serial 后端 */
    for (i = 0; i < 7; i++) {
        uart = qdev_new("apple-a5-uart");
        if (i == 0) {
            qdev_prop_set_bit(uart, "console", true);
        }
        sysbus_realize_and_unref(SYS_BUS_DEVICE(uart), &error_fatal);
        sysbus_mmio_map(SYS_BUS_DEVICE(uart), 0, A5_UART_BASES[i]);
        sysbus_connect_irq(SYS_BUS_DEVICE(uart), 0,
                           qdev_get_gpio_in(aic, A5_UART0_IRQ + i));
    }''', 1)
    open(p, 'w').write(s)
    print('patched machine (7 uarts)')
PY

cd build
make -j"$(nproc)" > /tmp/qb15.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb15.log; exit 1; }
echo "build OK"
