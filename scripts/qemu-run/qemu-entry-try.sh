#!/usr/bin/env bash
# 按反编译推测的条目布局试：
#   entry[0]=magic "CNTB", entry[1]=起始, entry[2]=长度, entry[3]=?, entry[4]=?
set -e
python3 - <<'PY'
import struct
def build(start, size, f3, f4, path):
    nand = bytearray(0x8000)
    o = 0x4000
    struct.pack_into('<I', nand, o+0x00, 0x53436667)
    struct.pack_into('<I', nand, o+0x04, 0x18 + 0x14)
    struct.pack_into('<I', nand, o+0x08, 0x2000)
    struct.pack_into('<I', nand, o+0x0C, 0x00010000)
    struct.pack_into('<I', nand, o+0x10, 1)
    e = 0x4018
    struct.pack_into('<I', nand, e+0x00, 0x434E5442)
    struct.pack_into('<I', nand, e+0x04, start)
    struct.pack_into('<I', nand, e+0x08, size)
    struct.pack_into('<I', nand, e+0x0C, f3)
    struct.pack_into('<I', nand, e+0x10, f4)
    open(path,'wb').write(nand)

build(0x2000, 0x6000, 0, 0, '/tmp/nand_a.bin')
build(0x4000, 0x2000, 0, 0, '/tmp/nand_b.bin')
print('built nand_a (start=0x2000,size=0x6000) / nand_b (0x4000,0x2000)')
PY

ART=/mnt/e/iOS/iboot-build/artifacts
for tag in a b; do
  echo "########## 条目 = $tag"
  cd "$HOME/qemu-8.2.0/build"
  timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
    -device loader,file="$ART/iBoot_nosig.bin",addr=0x9FF00000,force-raw=on \
    -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
    -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
    -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
    -device loader,file=/tmp/nand_$tag.bin,addr=0x81000000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -display none -monitor none -serial none \
    -d in_asm -D "$ART/e-$tag.log" 2>/dev/null || true
  echo "  读桩: $(grep -c '0x812002' "$ART/e-$tag.log" || echo 0)"
  echo "  最后块: $(grep -E '^0x[0-9a-f]+:' "$ART/e-$tag.log" | tail -1)"
done
