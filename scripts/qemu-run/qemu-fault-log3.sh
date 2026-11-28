#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'target/arm/tcg/tlb_helper.c'
s = open(p).read()
if 'A5DBG_FAULT' in s:
    print('already patched'); raise SystemExit

anchor = '''    uint32_t syn, exc, fsr, fsc;
'''
assert s.count(anchor) == 1, f'anchor count = {s.count(anchor)}'
ins = anchor + '''
    {
        static int a5dbg_budget = 80;
        if (a5dbg_budget > 0) {
            a5dbg_budget--;
            fprintf(stderr, "A5DBG_FAULT pc=%08" PRIx64 " addr=%08" PRIx64
                    " acc=%d fit=%d mmu=%d\\n",
                    (uint64_t)env->pc, (uint64_t)addr, (int)access_type,
                    (int)fi->type, mmu_idx);
        }
    }
'''
s = s.replace(anchor, ins, 1)
open(p, 'w').write(s)
print('added A5DBG_FAULT logging')
PY
cd build
make -j"$(nproc)" > /tmp/qb43.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:' /tmp/qb43.log; exit 1; }
echo "build OK"
