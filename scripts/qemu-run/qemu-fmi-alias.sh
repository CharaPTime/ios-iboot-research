#!/bin/bash
# iPad 2 (4.3) 的这条路径把 FMI 当作 0x31200000 使用（trace 里 0x31240044/0x31340044），
# 而设备树给的是 0x32000000 —— 两个地址都映射一份 FMI。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = '''    /* 4 个 NAND 控制器（h2fmi） */
    for (i = 0; i < 4; i++) {
        DeviceState *fmi = qdev_new("apple-a5-fmi");
        qdev_prop_set_uint32(fmi, "version", g_soc_a6x ? 5 : 3);
        sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);
        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0,
                        g_soc_a6x ? A5_FMI_BASES_6[i] : A5_FMI_BASES_43[i]);
    }'''
new = '''    /* NAND 控制器（h2fmi）：a5 在两个地址都映射（DT 用 0x320，代码路径用 0x312） */
    for (i = 0; i < 4; i++) {
        DeviceState *fmi = qdev_new("apple-a5-fmi");
        qdev_prop_set_uint32(fmi, "version", g_soc_a6x ? 5 : 3);
        sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);
        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0,
                        g_soc_a6x ? A5_FMI_BASES_6[i] : A5_FMI_BASES_43[i]);
    }
    if (!g_soc_a6x) {
        /* 同一批控制器的 0x31200000 别名 */
        for (i = 0; i < 4; i++) {
            DeviceState *fmi = qdev_new("apple-a5-fmi");
            qdev_prop_set_uint32(fmi, "version", 3);
            sysbus_realize_and_unref(SYS_BUS_DEVICE(fmi), &error_fatal);
            sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0, A5_FMI_BASES_6[i]);
        }
    }'''
assert old in s, 'FMI block not found'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('FMI now mapped at both 0x320 and 0x312 for a5')
PY
cd build
make -j"$(nproc)" > /tmp/qb53.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb53.log; exit 1; }
echo "build OK"
