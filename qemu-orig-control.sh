#!/usr/bin/env bash
# 对照实验：完全原版 iBoot（没有任何补丁、没有假设备）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/orig-serial.txt" \
  -d unimp,in_asm -D "$ART/orig.log" 2> "$ART/orig-err.txt" || true

echo "串口: $(stat -c%s "$ART/orig-serial.txt") bytes"
echo "MMIO 行: $(grep -c 'a5-' "$ART/orig.log")"
echo "UART(32500) 访问: $(grep -c '32500' "$ART/orig.log" || echo 0)"
echo "== 访问最多的地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/orig.log" | awk '{print $2}' | sort | uniq -c | sort -rn | head -6
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/orig.log" | tail -8
