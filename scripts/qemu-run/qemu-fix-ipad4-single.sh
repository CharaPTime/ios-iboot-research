#!/bin/bash
# 1) A6X 允许 1GB 内存；2) 先只创建 1 个 CPU（多核创建触发 QEMU 的 tcg ctx 断言，后面再解决）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()

old_ram = '''    if (machine->ram_size > A5_RAM_SIZE) {
        error_report("iPad 2 has at most %llu MiB of RAM",
                     (unsigned long long)(A5_RAM_SIZE / MiB));
        exit(1);
    }'''
new_ram = '''    if (machine->ram_size > (g_soc_a6x ? 1024 * MiB : A5_RAM_SIZE)) {
        error_report("machine has at most %llu MiB of RAM",
                     (unsigned long long)((g_soc_a6x ? 1024 * MiB : A5_RAM_SIZE) / MiB));
        exit(1);
    }'''
assert old_ram in s, 'ram check not found'
s = s.replace(old_ram, new_ram, 1)

old_ncpu = '    int ncpu = g_soc_a6x ? 2 : 1;'
new_ncpu = '    int ncpu = 1;   /* TODO: A6X 双核创建会触发 QEMU tcg ctx 断言，暂用单核 */'
assert old_ncpu in s
s = s.replace(old_ncpu, new_ncpu, 1)

open(p, 'w').write(s)
print('patched ram cap + single cpu')
PY
cd build
make -j"$(nproc)" > /tmp/qb39.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb39.log; exit 1; }
echo "build OK"
