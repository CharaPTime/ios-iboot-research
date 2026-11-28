#!/bin/bash
# 在 QEMU 的 CP15 表里登记 Apple A6X 的实现定义寄存器（opc1=1, CRn=15, CRm=2, opc2=0..7）
# 统一按 ARM_CP_NOP 处理：写忽略、读返回 0。这样 cortex-a9 模型也能跑 A6X 的 iBoot。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'target/arm/helper.c'
s = open(p).read()
if 'APPLE_AMC_0' in s:
    print('already patched'); raise SystemExit

anchor = '''    { .name = "NMRR", .cp = 15, .crn = 10, .crm = 2,
      .opc1 = 0, .opc2 = 1, .access = PL1_RW, .type = ARM_CP_NOP },
};'''
add = '''    { .name = "NMRR", .cp = 15, .crn = 10, .crm = 2,
      .opc1 = 0, .opc2 = 1, .access = PL1_RW, .type = ARM_CP_NOP },
    /* Apple A6X (Swift) implementation-defined registers: iBoot's early
     * AMC/L2 setup touches p15, 1, c15, c2, {0..7}. Treat as NOP so the
     * generic cortex-a9 model can run A6X firmware. */
    { .name = "APPLE_AMC_0", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 0, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_1", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 1, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_2", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 2, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_3", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 3, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_4", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 4, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_5", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 5, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_6", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 6, .access = PL1_RW, .type = ARM_CP_NOP },
    { .name = "APPLE_AMC_7", .cp = 15, .crn = 15, .crm = 2,
      .opc1 = 1, .opc2 = 7, .access = PL1_RW, .type = ARM_CP_NOP },
};'''
assert anchor in s, 'cp_regs anchor not found'
s = s.replace(anchor, add, 1)
open(p, 'w').write(s)
print('registered 8 IMPDEF CP15 regs')
PY
cd build
make -j"$(nproc)" > /tmp/qb40.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:' /tmp/qb40.log; exit 1; }
echo "build OK"
