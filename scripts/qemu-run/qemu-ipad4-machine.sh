#!/bin/bash
# 给机器加 A6X 变体：-M ipad4（双核、chipid 0x8955、FMI version 5）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
# ---------- FMI: 版本可配 ----------
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()
if 'uint32_t version;' not in s:
    s = s.replace('''    uint32_t regs[FMI_WORDS];
    uint32_t cmd_count;''', '''    uint32_t regs[FMI_WORDS];
    uint32_t cmd_count;
    uint32_t version;          /* 3 = A5, 5 = A6X */''', 1)
    s = s.replace('''    case R_FMI_HW_VERSION:
        return 0x00030001u;           /* FMI_VERSION 3 / minor 1 */''',
'''    case R_FMI_HW_VERSION:
        return (s->version << 16) | 0x0001u;''', 1)
    s = s.replace('''static void fmi_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    dc->realize = fmi_realize;''',
'''static Property fmi_props[] = {
    DEFINE_PROP_UINT32("version", AppleA5FMIState, version, 3),
    DEFINE_PROP_END_OF_LIST(),
};

static void fmi_class_init(ObjectClass *klass, void *data)
{
    DeviceClass *dc = DEVICE_CLASS(klass);
    dc->realize = fmi_realize;
    device_class_set_props(dc, fmi_props);''', 1)
    open(p, 'w').write(s)
    print('FMI: version property added')

# ---------- 机器：A6X 变体 ----------
p = 'hw/arm/apple_a5.c'
s = open(p).read()

if 'g_soc_a6x' not in s:
    s = s.replace('static void ipad2_init(MachineState *machine)',
                  '/* 由 ipad4 机器在调用共享 init 前置位 */\nstatic bool g_soc_a6x;\n\nstatic void ipad2_init(MachineState *machine)', 1)

    # CPU 数量
    old_cpu = '''    cpuobj = object_new(machine->cpu_type);
    cpu = ARM_CPU(cpuobj);
    object_property_set_link(OBJECT(cpu), "memory", OBJECT(sysmem),
                             &error_abort);
    qdev_realize(DEVICE(cpu), NULL, &error_fatal);'''
    new_cpu = '''    int ncpu = g_soc_a6x ? 2 : 1;

    for (i = 0; i < ncpu; i++) {
        Object *co = object_new(machine->cpu_type);
        object_property_set_link(OBJECT(co), "memory", OBJECT(sysmem),
                                 &error_abort);
        qdev_realize(DEVICE(co), NULL, &error_fatal);
        if (i == 0) {
            cpuobj = co;
            cpu = ARM_CPU(co);
        }
    }'''
    assert old_cpu in s, 'cpu block not found'
    s = s.replace(old_cpu, new_cpu, 1)

    # FMI 版本
    old_fmi = '''        DeviceState *fmi = qdev_new("apple-a5-fmi");
        sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);'''
    new_fmi = '''        DeviceState *fmi = qdev_new("apple-a5-fmi");
        qdev_prop_set_uint32(fmi, "version", g_soc_a6x ? 5 : 3);
        sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);'''
    assert old_fmi in s, 'fmi block not found'
    s = s.replace(old_fmi, new_fmi, 1)

    # 新机器类型
    old_cls = 'DEFINE_MACHINE("ipad2", ipad2_machine_init)'
    new_cls = '''static void ipad4_init(MachineState *machine)
{
    g_soc_a6x = true;
    ipad2_init(machine);
}

static void ipad4_machine_init(MachineClass *mc)
{
    mc->desc = "Apple A6X / iPad 4 (skeleton)";
    mc->init = ipad4_init;
    mc->default_cpu_type = ARM_CPU_TYPE_NAME("cortex-a9");
    mc->max_cpus = 2;
    mc->default_ram_size = 1024 * MiB;
}

DEFINE_MACHINE("ipad2", ipad2_machine_init)
DEFINE_MACHINE("ipad4", ipad4_machine_init)'''
    assert old_cls in s
    s = s.replace(old_cls, new_cls, 1)
    open(p, 'w').write(s)
    print('machine: ipad4 variant added')
PY
cd build
make -j"$(nproc)" > /tmp/qb37.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb37.log; exit 1; }
echo "build OK"
./qemu-system-arm -M help 2>/dev/null | grep -i ipad
