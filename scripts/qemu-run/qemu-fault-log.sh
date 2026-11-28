#!/bin/bash
# 在 ARM 的异常路径上加日志：打印出错的 PC、地址、访问类型
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'target/arm/tcg/tlb_helper.c'
s = open(p).read()

if 'A5DBG_ABORT' in s:
    print('already patched'); raise SystemExit

# 1) 事务失败（外设访问报错）
anchor1 = '''void arm_cpu_do_transaction_failed(CPUState *cs, hwaddr physaddr,
                                   vaddr addr, unsigned size,
                                   MMUAccessType access_type,
                                   int mmu_idx, MemTxAttrs attrs,
                                   MemTxResult response, uintptr_t retaddr)
{'''
assert anchor1 in s, 'transaction_failed anchor missing'
s = s.replace(anchor1, anchor1 + '''
    fprintf(stderr, "A5DBG_ABORT txn pc=%08" PRIx64 " addr=%08" PRIx64
            " phys=%08" PRIx64 " size=%u type=%d\\n",
            (uint64_t)retaddr, (uint64_t)addr, (uint64_t)physaddr, size,
            (int)access_type);
''', 1)

# 2) 非对齐访问
anchor2 = '''void arm_cpu_do_unaligned_access(CPUState *cs, vaddr vaddr,
                                  MMUAccessType access_type,
                                  int mmu_idx, uintptr_t retaddr)
{'''
assert anchor2 in s, 'unaligned anchor missing'
s = s.replace(anchor2, anchor2 + '''
    fprintf(stderr, "A5DBG_ABORT unaligned pc=%08" PRIx64 " addr=%08" PRIx64
            " type=%d\\n", (uint64_t)retaddr, (uint64_t)vaddr, (int)access_type);
''', 1)

# 3) tlb fill 失败（地址翻译失败）
anchor3 = '''bool arm_cpu_tlb_fill(CPUState *cs, vaddr address, int size,
                      MMUAccessType access_type, int mmu_idx,
                      bool probe, uintptr_t retaddr)
{'''
assert anchor3 in s, 'tlb_fill anchor missing'
s = s.replace(anchor3, anchor3 + '''
    {
        static int a5dbg_budget = 40;
        if (a5dbg_budget > 0) {
            a5dbg_budget--;
            fprintf(stderr, "A5DBG_TLB pc=%08" PRIx64 " addr=%08" PRIx64
                    " size=%d type=%d mmu=%d\\n",
                    (uint64_t)retaddr, (uint64_t)address, size,
                    (int)access_type, mmu_idx);
        }
    }
''', 1)

open(p, 'w').write(s)
print('added A5DBG logging to tlb_helper.c')
PY
cd build
make -j"$(nproc)" > /tmp/qb41.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:' /tmp/qb41.log; exit 1; }
echo "build OK"
