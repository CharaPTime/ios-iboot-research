#!/bin/bash
# 按 A5 的写法创建 CPU（我们之前根本没建 CPU，所以 first_cpu 为 NULL 导致段错误）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a4.c'
s = open(p).read()

old = '''    {
        ARMCPU *cpu = ARM_CPU(first_cpu);
        cpu->env.regs[15] = 0x0;
        cpu->env.thumb = 0;
    }'''
new = '''    {
        Object *co = object_new(machine->cpu_type);
        ARMCPU *cpu;
        object_property_set_link(OBJECT(co), "memory", OBJECT(sysmem), &error_abort);
        qdev_realize(DEVICE(co), NULL, &error_fatal);
        cpu = ARM_CPU(co);
        cpu->env.regs[15] = 0x0;
        cpu->env.thumb = 0;
    }'''
assert old in s, 'cpu anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('CPU creation fixed')
PY
cd build
make -j"$(nproc)" > /tmp/qb76.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb76.log; exit 1; }
echo build OK
