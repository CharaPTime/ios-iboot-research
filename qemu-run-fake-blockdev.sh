#!/usr/bin/env bash
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"

# 假 NAND 数据：先放全 0（16 MiB 太大，只放 64 KiB，其余 RAM 本来就是 0）
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobsszero.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/nand_struct.bin,addr=0x9FF39E20,force-raw=on \
  -device loader,file=/tmp/nand_cave.bin,addr=0x9FF3D000,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fb-serial.txt" \
  -d unimp,in_asm -D "$ART/fb.log" 2> "$ART/fb-err.txt" || true

echo "串口: $(stat -c%s "$ART/fb-serial.txt") bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/fb.log")"
echo "== 最后 10 个执行块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fb.log" | tail -10
echo "== 翻译块数: $(grep -c '^IN:' "$ART/fb.log") =="
