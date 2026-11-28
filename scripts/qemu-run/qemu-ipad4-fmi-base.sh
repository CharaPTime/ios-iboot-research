#!/bin/bash
# iPad 4 (6.1.3) 的 FMI 在 0x31200000（trace 里出现了 0x3134xxxx/0x3124xxxx 的访问），
# 和 iPad 2 (4.3) 的 0x32000000 不同。a6x 时改用 0x312 基址。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = '''/* 4.3 的设备树里 FMI 在 0x32000000（iOS 9 的 hwregbase.h 才是 0x31200000），
 * 以设备树为准：4 个控制器依次 +0x100000 */
static const hwaddr A5_FMI_BASES[4] = { 0x32000000, 0x32100000, 0x32200000, 0x32300000 };'''
new = '''/* FMI 基址按固件版本不同：
 *   iPad 2 / 4.3  -> 0x32000000（4.3 设备树）
 *   iPad 4 / 6.1.3-> 0x31200000（trace 实测，与 9.x 源码一致） */
static const hwaddr A5_FMI_BASES_43[4] = { 0x32000000, 0x32100000, 0x32200000, 0x32300000 };
static const hwaddr A5_FMI_BASES_6[4]  = { 0x31200000, 0x31300000, 0x31400000, 0x31500000 };'''
assert old in s, 'FMI bases block not found'
s = s.replace(old, new, 1)

old_use = '''        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0, A5_FMI_BASES[i]);'''
new_use = '''        sysbus_mmio_map(SYS_BUS_DEVICE(fmi), 0,
                        g_soc_a6x ? A5_FMI_BASES_6[i] : A5_FMI_BASES_43[i]);'''
assert old_use in s
s = s.replace(old_use, new_use, 1)
open(p, 'w').write(s)
print('FMI base now soc-dependent')
PY
cd build
make -j"$(nproc)" > /tmp/qb44.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb44.log; exit 1; }
echo "build OK"

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4j-serial.txt" \
  -d unimp -D "$ART/ipad4j.log" 2> "$ART/ipad4j-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4j-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/ipad4j-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4j.log" 2>/dev/null)"
echo "FMI 访问: $(grep -c 'a5-fmi' "$ART/ipad4j.log" 2>/dev/null)"
echo "== FMI 访问样本 =="
grep 'a5-fmi' "$ART/ipad4j.log" | head -10
echo "== 尾部 =="
tail -5 "$ART/ipad4j.log"
