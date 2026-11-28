#!/usr/bin/env bash
# 用原版 iBoot 测新 FMI：看能否过 NAND 控制器等待
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fmi2-serial.txt" \
  -d unimp,in_asm -D "$ART/fmi2.log" 2> "$ART/fmi2-err.txt" || true

echo "串口: $(stat -c%s "$ART/fmi2-serial.txt") bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/fmi2.log")  FMI: $(grep -c 'a5-fmi' "$ART/fmi2.log")"
echo "UART: $(grep -c '32500' "$ART/fmi2.log" || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fmi2.log" | tail -10
