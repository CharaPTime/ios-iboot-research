#!/bin/bash
# hack：命令完成后直接把"完成标志"写进 iBoot 的控制器上下文（绕过中断）
#   上下文数组在 0x9FF39E20，每条 0x54 字节，完成标志在 +0x4C
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

anchor = '''        s->page_valid = 1;
        s->regs[R_FMC_STATUS >> 2] = 1;   /* 立刻完成 */
        return;'''
new = '''        s->page_valid = 1;
        s->regs[R_FMC_STATUS >> 2] = 1;   /* 立刻完成 */

        /* 直接置位 iBoot 的控制器上下文完成标志（0x9FF39E20 + ce*0x54 + 0x4C） */
        {
            uint32_t one = 1;
            int ce;
            for (ce = 0; ce < 4; ce++) {
                address_space_write(&address_space_memory,
                                    0x9FF39E20ull + (uint64_t)ce * 0x54ull + 0x4Cull,
                                    MEMTXATTRS_UNSPECIFIED, &one, 4);
            }
        }
        return;'''
assert anchor in s, 'cmd completion anchor'
s = s.replace(anchor, new, 1)
open(p, 'w').write(s)
print('FMI: completion flag poke added')
PY
cd build
make -j"$(nproc)" > /tmp/qb63.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb63.log; exit 1; }
echo build OK
