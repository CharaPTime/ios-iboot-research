#!/bin/bash
# 修正 A4 机器：不调用 arm_load_kernel（空 bootinfo 会干扰），直接设 PC=0
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a4.c'
s = open(p).read()
old = '''    arm_load_kernel(ARM_CPU(first_cpu), machine, &(struct arm_boot_info){0});'''
new = '''    {
        ARMCPU *cpu = ARM_CPU(first_cpu);
        cpu->env.regs[15] = 0x0;
        cpu->env.thumb = 0;
        cpu->env.cpsr = CPSR_M_SVC | CPSR_I | CPSR_F;
    }'''
assert old in s, 'boot anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('PC set to 0')
PY
cd build
make -j"$(nproc)" > /tmp/qb74.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb74.log; exit 1; }
echo build OK
