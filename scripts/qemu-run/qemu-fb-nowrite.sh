#!/usr/bin/env bash
# 试验：把 mtd_bdev_write（0xd30）直接改成返回 0，让"写 NAND"变成空操作
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot_nowrite.bin'
d = bytearray(open(src,'rb').read())
off = 0xd30
print('before:', d[off:off+4].hex())
d[off:off+2] = struct.pack('<H', 0x2000)   # movs r0,#0
d[off+2:off+4] = struct.pack('<H', 0x4770) # bx lr
print('after :', d[off:off+4].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot_nowrite.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial file:"$ART/fb2-serial.txt" \
  -d unimp,in_asm -D "$ART/fb2.log" 2> "$ART/fb2-err.txt" || true

echo "串口: $(stat -c%s "$ART/fb2-serial.txt") bytes"
head -c 300 "$ART/fb2-serial.txt" | cat -v
echo "翻译块: $(grep -c '^IN:' "$ART/fb2.log")"
echo "== 最后 6 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fb2.log" | tail -6
