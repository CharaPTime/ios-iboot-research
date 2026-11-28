#!/usr/bin/env bash
# 用 cave + 入口跳转实现"除数为 0 时返回 0"的 __udivdi3 补丁
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/udiv.o udiv_cave.s
arm-none-eabi-objcopy -O binary -j .text /tmp/udiv.o /tmp/udiv_cave.bin
echo "cave: $(stat -c%s /tmp/udiv_cave.bin) bytes"
arm-none-eabi-objdump -d /tmp/udiv.o | tail -20

python3 - <<'PY'
import struct
CAVE = 0x8F000000          # A6X RAM 里我们预载 cave 的位置
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_udiv.bin'
d = bytearray(open(src,'rb').read())
off = 0x34410
print('before:', d[off:off+8].hex())
# ldr r3,[pc,#0] ; bx r3 ; .word (CAVE|1)
d[off:off+2] = struct.pack('<H', 0x4B00)
d[off+2:off+4] = struct.pack('<H', 0x4718)
struct.pack_into('<I', d, off+4, CAVE | 1)
print('after :', d[off:off+8].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_udiv.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/udiv_cave.bin,addr=0x8F000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4-udiv-serial.txt" \
  -d unimp,in_asm -D "$ART/ipad4-udiv.log" 2> "$ART/ipad4-udiv-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4-udiv-serial.txt" 2>/dev/null) bytes"
head -c 200 "$ART/ipad4-udiv-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4-udiv.log")  翻译块: $(grep -c '^IN:' "$ART/ipad4-udiv.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-udiv.log" | tail -8
