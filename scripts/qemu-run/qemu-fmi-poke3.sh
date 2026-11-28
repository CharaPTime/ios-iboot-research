#!/bin/bash
# 两个等待标志：ctx+0x4C 与 ctx+0x50，一并置位
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()
old = '''            for (ce = 0; ce < 4; ce++) {
                address_space_write(&address_space_memory,
                                    0x9FF39E20ull + (uint64_t)ce * 0x54ull + 0x4Cull,
                                    MEMTXATTRS_UNSPECIFIED, &one, 4);
            }'''
new = '''            for (ce = 0; ce < 4; ce++) {
                uint64_t base = 0x9FF39E20ull + (uint64_t)ce * 0x54ull;
                address_space_write(&address_space_memory, base + 0x4Cull,
                                    MEMTXATTRS_UNSPECIFIED, &one, 4);
                address_space_write(&address_space_memory, base + 0x50ull,
                                    MEMTXATTRS_UNSPECIFIED, &one, 4);
            }'''
assert old in s, 'poke anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('FMI: poke 0x4C and 0x50')
PY
cd build
make -j"$(nproc)" > /tmp/qb69.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb69.log; exit 1; }
echo build OK
