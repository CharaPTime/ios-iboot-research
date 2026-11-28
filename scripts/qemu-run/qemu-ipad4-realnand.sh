#!/usr/bin/env bash
# iPad 4：用真机几何造的假 NAND 跑一次，看 FMI 行为
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_rsa_debug_cp15.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/ipad4_nand.img,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4-realnand-serial.txt" \
  -d unimp,in_asm -D "$ART/ipad4-realnand.log" 2> "$ART/ipad4-realnand-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4-realnand-serial.txt" 2>/dev/null) bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4-realnand.log")  翻译块: $(grep -c '^IN:' "$ART/ipad4-realnand.log")"
echo "FMI 访问: $(grep -c 'a5-fmi' "$ART/ipad4-realnand.log" || echo 0)"
echo "== 最后 6 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-realnand.log" | tail -6
