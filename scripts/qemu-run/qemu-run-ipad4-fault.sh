#!/bin/bash
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4h-serial.txt" \
  -d unimp -D "$ART/ipad4h.log" 2> "$ART/ipad4h-err.txt" || true

echo "== A5DBG 日志（前 20 行）=="
grep 'A5DBG' "$ART/ipad4h-err.txt" | head -20
echo "== 计数: $(grep -c 'A5DBG' "$ART/ipad4h-err.txt") =="
echo "串口: $(stat -c%s "$ART/ipad4h-serial.txt" 2>/dev/null) bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4h.log" 2>/dev/null)"
