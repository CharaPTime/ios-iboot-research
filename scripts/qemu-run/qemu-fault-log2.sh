#!/bin/bash
# 在 arm_deliver_fault()（对齐/权限/翻译异常的统一出口）加日志
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'target/arm/tcg/tlb_helper.c'
s = open(p).read()
if 'A5DBG_FAULT' in s:
    print('already patched'); raise SystemExit

import re
m = re.search(r'static void arm_deliver_fault\([^)]*\)\n\{\n', s)
assert m, 'arm_deliver_fault not found'
ins = '''    {
        static int a5dbg_budget = 60;
        if (a5dbg_budget > 0) {
            a5dbg_budget--;
            fprintf(stderr, "A5DBG_FAULT pc=%08" PRIx64 " addr=%08" PRIx64
                    " type=%d fi=%d mmu=%d\\n",
                    (uint64_t)env->pc, (uint64_t)addr, (int)access_type,
                    (int)fi->type, mmu_idx);
        }
    }
'''
s = s[:m.end()] + ins + s[m.end():]
open(p, 'w').write(s)
print('added A5DBG_FAULT logging')
PY
cd build
make -j"$(nproc)" > /tmp/qb42.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:' /tmp/qb42.log; exit 1; }
echo "build OK"
