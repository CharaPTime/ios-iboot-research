#!/usr/bin/env bash
# 按反编译得到的格式造 syscfg 条目：
#   头 @0x4000（0x18 字节），条目 @0x4018 + i*0x14，首字 = "CNTB"(0x434E5442)
set -e
python3 - <<'PY'
import struct
nand = bytearray(0x8000)
off = 0x4000
struct.pack_into('<I', nand, off + 0x00, 0x53436667)   # magic
struct.pack_into('<I', nand, off + 0x04, 0x18 + 0x14)  # used
struct.pack_into('<I', nand, off + 0x08, 0x2000)       # total
struct.pack_into('<I', nand, off + 0x0C, 0x00010000)   # version
struct.pack_into('<I', nand, off + 0x10, 1)            # entries = 1
struct.pack_into('<I', nand, off + 0x14, 0)
# 第 0 个条目
e = 0x4018
struct.pack_into('<I', nand, e + 0x00, 0x434E5442)     # "CNTB"
for i in range(4):
    struct.pack_into('<I', nand, e + 4 + i*4, 0)
open('/tmp/fake_nand3.bin','wb').write(nand)
print('syscfg head + 1 entry (CNTB) @0x4018')
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nosig.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand3.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ent-serial.txt" \
  -d int,in_asm -D "$ART/ent.log" 2> "$ART/ent-err.txt" || true

echo "串口: $(stat -c%s "$ART/ent-serial.txt") bytes"
echo "读桩: $(grep -c '0x812002' "$ART/ent.log" || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ent.log" | tail -10
