#!/bin/bash
# 修 "RAMBlock already registered"：machine 自己建了 a5.ram，又声明了 default_ram_id 同名
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'default_ram_id' in s:
    s = '\n'.join(l for l in s.split('\n') if 'default_ram_id' not in l)
    open(p, 'w').write(s)
    print('removed default_ram_id')
s = open(p).read()
if 'memory_region_init_ram(ram, NULL, "a5.ram"' in s:
    s = s.replace('memory_region_init_ram(ram, NULL, "a5.ram"',
                  'memory_region_init_ram(ram, NULL, "a5.ram.0"')
    open(p, 'w').write(s)
    print('renamed ram block')
PY
cd build
make -j"$(nproc)" > /tmp/qb7.log 2>&1 || { echo "build FAILED"; grep -m6 -E 'error:|Error [0-9]' /tmp/qb7.log; exit 1; }
echo "build OK"
