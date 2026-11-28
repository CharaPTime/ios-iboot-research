#!/bin/bash
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 6 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$HOME/ipsw/ipad4/iBoot.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d in_asm -D "$ART/ipad4-inasm.log" 2>/dev/null
echo "串口: 0"
echo "== 最后 12 个翻译块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-inasm.log" | tail -12
echo "== 日志行数: $(wc -l < "$ART/ipad4-inasm.log") =="
