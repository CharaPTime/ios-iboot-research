#!/usr/bin/env bash
# 实验：让 image3 签名校验函数直接返回 0（成功），看 iBoot 是否继续
set -e
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_fakebdev3.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nosig.bin'
d = bytearray(open(src,'rb').read())
off = 0x13cc8
print('before:', d[off:off+4].hex())
d[off:off+2] = struct.pack('<H', 0x2000)   # movs r0, #0
d[off+2:off+4] = struct.pack('<H', 0x4770) # bx lr
print('after :', d[off:off+4].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nosig.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/nosig-serial.txt" \
  -d int,in_asm -D "$ART/nosig.log" 2> "$ART/nosig-err.txt" || true

echo "串口: $(stat -c%s "$ART/nosig-serial.txt") bytes"
echo "MMIO 行: $(grep -c '^IN:' "$ART/nosig.log")"
echo "读桩: $(grep -c '0x812002' "$ART/nosig.log" || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/nosig.log" | tail -10
