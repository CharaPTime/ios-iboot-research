#!/bin/bash
# 现象：加了 1 MiB 后，异常地址正好下移 1 MiB（0x3FFFFFFC → 0x3FEFFFFC）
# => 代码在 RAM 起点下方"向下"访问。给 0x30000000 起加 256 MiB 看看。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a4.c'
s = open(p).read()
s = s.replace('memory_region_init_ram(pre, NULL, "a4.preram", 0x100000, &error_fatal);',
              'memory_region_init_ram(pre, NULL, "a4.preram", 0x10000000, &error_fatal);')
s = s.replace('memory_region_add_subregion(sysmem, 0x3FF00000ull, pre);',
              'memory_region_add_subregion(sysmem, 0x30000000ull, pre);')
open(p, 'w').write(s)
print('pre-ram: 0x30000000 + 256 MiB')
PY
cd build
make -j"$(nproc)" > /tmp/qb79.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb79.log; exit 1; }
echo build OK
