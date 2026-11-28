#!/usr/bin/env bash
# 组合：打好 --rsa --debug 的 iBoot + 我们的入口注册钩子 + 假 NAND
set -e
ART=/mnt/e/iOS/iboot-build/artifacts

python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_rsa_debug.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_rsa_debug_hook.bin'
d = bytearray(open(src,'rb').read())
off = 0x30c
print('main ptr: %#x -> 0x81202001' % struct.unpack_from('<I', d, off)[0])
struct.pack_into('<I', d, off, 0x81202001)
open(dst,'wb').write(d)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_rsa_debug_hook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/combo-serial.txt" \
  -d unimp,in_asm -D "$ART/combo.log" 2> "$ART/combo-err.txt" || true

echo "串口: $(stat -c%s "$ART/combo-serial.txt" 2>/dev/null) bytes"
head -c 400 "$ART/combo-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/combo.log")  翻译块: $(grep -c '^IN:' "$ART/combo.log")"
echo "读桩: $(grep -c '0x812002' "$ART/combo.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/combo.log" | tail -8
