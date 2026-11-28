#!/bin/bash
# 在 unimp 写处理里，遇到 0x3F103020（PMGR 复位）就打印 PC/LR，定位"谁触发了复位"
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

old = '''static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{'''
new = '''#include "cpu.h"

static void a5_unimp_write(void *opaque, hwaddr off, uint64_t val, unsigned size)
{
    if ((0x3F100000ull + off) == 0x3F103020ull && current_cpu) {
        CPUARMState *env = cpu_env(current_cpu);
        qemu_log_mask(LOG_UNIMP,
                      "PMGR-RESET384-> pc=0x%08x lr=0x%08x r0=0x%08x\\n",
                      (uint32_t)env->regs[15], (uint32_t)env->regs[14],
                      (uint32_t)env->regs[0]);
    }'''
assert old in s, 'unimp write anchor'
s = s.replace(old, new, 1)
if '#include "cpu.h"' not in s.split('#include "hw/sysbus.h"')[0]:
    pass
open(p, 'w').write(s)
print('added PC logging on PMGR reset write')
PY
cd build
make -j"$(nproc)" > /tmp/qb86.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb86.log; exit 1; }
echo build OK
