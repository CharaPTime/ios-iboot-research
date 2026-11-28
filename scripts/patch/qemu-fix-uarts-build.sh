#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
# 1) 把 uart_props 挪到 class_init 之前
p = 'hw/char/apple_a5_uart.c'
s = open(p).read()
block = '''static Property uart_props[] = {
    DEFINE_PROP_BOOL("console", AppleA5UartState, is_console, false),
    DEFINE_PROP_END_OF_LIST(),
};

'''
if block in s:
    s = s.replace(block, '')
    s = s.replace('static void uart_class_init(ObjectClass *klass, void *data)',
                  block + 'static void uart_class_init(ObjectClass *klass, void *data)')
    open(p, 'w').write(s)
    print('moved uart_props')

# 2) machine 里声明循环变量
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'int i;' not in s:
    s = s.replace('    DeviceState *aic, *uart;\n    Object *cpuobj;',
                  '    DeviceState *aic, *uart;\n    int i;\n    Object *cpuobj;', 1)
    open(p, 'w').write(s)
    print('declared i')
PY
cd build
make -j"$(nproc)" > /tmp/qb16.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb16.log; exit 1; }
echo "build OK"
