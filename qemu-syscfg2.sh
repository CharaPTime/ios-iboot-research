#!/usr/bin/env bash
# 按 Ghidra 反编译出的字段顺序重建 syscfg 头：
#   +0x00 magic 0x53436667
#   +0x04 used bytes
#   +0x08 total bytes
#   +0x0C version
#   +0x10 entries
set -e
python3 - <<'PY'
import struct
nand = bytearray(0x8000)
off = 0x4000
struct.pack_into('<I', nand, off + 0x00, 0x53436667)   # magic
struct.pack_into('<I', nand, off + 0x04, 0x18)         # used
struct.pack_into('<I', nand, off + 0x08, 0x2000)       # total
struct.pack_into('<I', nand, off + 0x0C, 0x00010000)   # version
struct.pack_into('<I', nand, off + 0x10, 0)            # entries = 0
struct.pack_into('<I', nand, off + 0x14, 0)
open('/tmp/fake_nand2.bin','wb').write(nand)
print('syscfg: magic=%#x used=%#x total=%#x version=%#x entries=0' % (0x53436667, 0x18, 0x2000, 0x10000))
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev3.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk3.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/syscfg-serial.txt" \
  -d int,in_asm -D "$ART/syscfg.log" 2> "$ART/syscfg-err.txt" || true

echo "串口: $(stat -c%s "$ART/syscfg-serial.txt") bytes"; head -c 200 "$ART/syscfg-serial.txt" | cat -v; echo
echo "Undefined: $(grep -c 'Undefined Instruction' "$ART/syscfg.log" || echo 0)"
echo "IRQ: $(grep -c 'Taking exception 5' "$ART/syscfg.log" || echo 0)"
echo "读桩次数: $(grep -c '0x812002' "$ART/syscfg.log" || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/syscfg.log" | tail -10
