#!/bin/bash
# 数据异常地址 0x3FFFFFFC —— 正好在 RAM 起点(0x40000000)下方 4 字节。
# 说明 FreeiBoot 会访问 RAM 边界前的地址；给 0x3FF00000 起补 1 MiB 内存。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a4.c'
s = open(p).read()
old = '''    /* 主存 */'''
new = '''    /* RAM 起点下方 1 MiB（FreeiBoot 会访问 0x3FFFFFFC 附近） */
    {
        MemoryRegion *pre = g_new(MemoryRegion, 1);
        memory_region_init_ram(pre, NULL, "a4.preram", 0x100000, &error_fatal);
        memory_region_add_subregion(sysmem, 0x3FF00000ull, pre);
    }

    /* 主存 */'''
assert old in s, 'ram anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('added 1 MiB below RAM base')
PY
cd build
make -j"$(nproc)" > /tmp/qb78.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb78.log; exit 1; }
echo build OK
