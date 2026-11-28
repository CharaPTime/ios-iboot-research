#!/bin/bash
# 4.3 的 miu_init 只做「读 SCRATCH0 >> 24 与 epoch 比较」，写入是在上一级（LLB）完成的。
# 我们跳过了 LLB，所以要在机器初始化时把 SCRATCH0 的顶字节预置成安全 epoch（0x11）。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'A5_SECURITY_EPOCH' not in s:
    s = s.replace('static uint32_t a5_pmgr_scratch[8];',
                  'static uint32_t a5_pmgr_scratch[8] = { [0] = 0x11000000u };\n'
                  '/* 真机上是 LLB 把安全 epoch 写进 SCRATCH0 的高字节；我们跳过了 LLB，\n'
                  ' * 所以机器初始化时就把它预置好（epoch = 0x11，来自 img3 的 SEPO 标签）。 */\n'
                  '#define A5_SECURITY_EPOCH 0x11', 1)
    open(p, 'w').write(s)
    print('seeded PMGR scratch0 with epoch 0x11')
PY
cd build
make -j"$(nproc)" > /tmp/qb13.log 2>&1 || { echo "build FAILED"; grep -m6 -E 'error:|Error [0-9]' /tmp/qb13.log; exit 1; }
echo "build OK"
