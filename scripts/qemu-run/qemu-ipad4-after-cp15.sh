#!/bin/bash
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 6 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4g-serial.txt" \
  -d in_asm -D "$ART/ipad4g-inasm.log" 2>/dev/null
echo "串口: $(stat -c%s "$ART/ipad4g-serial.txt") bytes"
echo "== 最后 10 个执行块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4g-inasm.log" | tail -10
echo "== 翻译块总数: $(grep -c '^IN:' "$ART/ipad4g-inasm.log") =="
