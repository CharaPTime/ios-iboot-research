#!/bin/bash
# 关键发现：4.3 的设备树里 FMI 基址是 0x32000000（出现 6 次），根本没有 0x31200000。
# 我们的 FMI 模型挂错了地址，所以 iBoot 全落到 catch-all。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = 'static const hwaddr A5_FMI_BASES[4] = { 0x31200000, 0x31300000, 0x31400000, 0x31500000 };'
new = '''/* 4.3 的设备树里 FMI 在 0x32000000（iOS 9 的 hwregbase.h 才是 0x31200000），
 * 以设备树为准：4 个控制器依次 +0x100000 */
static const hwaddr A5_FMI_BASES[4] = { 0x32000000, 0x32100000, 0x32200000, 0x32300000 };'''
assert old in s, 'FMI base line not found'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('FMI bases moved to 0x32000000..')
PY
cd build
make -j"$(nproc)" > /tmp/qb36.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb36.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fmi3-serial.txt" \
  -d unimp,in_asm -D "$ART/fmi3.log" 2> "$ART/fmi3-err.txt" || true
echo "串口: $(stat -c%s "$ART/fmi3-serial.txt" 2>/dev/null) bytes"; head -c 400 "$ART/fmi3-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fmi3.log")  FMI: $(grep -c 'a5-fmi' "$ART/fmi3.log")  CMD: $(grep -c 'CMD 0x' "$ART/fmi3.log")"
echo "== FMI 访问（前 20）=="
grep 'a5-fmi' "$ART/fmi3.log" | head -20
echo "== 最后 6 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fmi3.log" | tail -6
