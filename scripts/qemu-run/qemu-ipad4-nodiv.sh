#!/usr/bin/env bash
# iPad 4：在 rsa+debug+cp15 之上，把 __udivdi3 改成"直接返回 0"，绕过 FTL 几何缺失导致的除零
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_nodiv.bin'
d = bytearray(open(src,'rb').read())
off = 0x34410
print('before:', d[off:off+12].hex())
# mov r0,#0 ; mov r1,#0 ; bx lr
struct.pack_into('<III', d, off, 0xE3A00000, 0xE3A01000, 0xE12FFF1E)
print('after :', d[off:off+12].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_nodiv.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4-nodiv-serial.txt" \
  -d unimp,in_asm -D "$ART/ipad4-nodiv.log" 2> "$ART/ipad4-nodiv-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4-nodiv-serial.txt" 2>/dev/null) bytes"
head -c 300 "$ART/ipad4-nodiv-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4-nodiv.log")  翻译块: $(grep -c '^IN:' "$ART/ipad4-nodiv.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-nodiv.log" | tail -8
