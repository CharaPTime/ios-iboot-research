#!/bin/bash
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 6 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d in_asm -D "$ART/ipad4k-inasm.log" 2>/dev/null
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4k-inasm.log" | tail -8
echo "== 自旋地址（b 到自身）=="
grep -nE 'b +#0x[0-9a-f]+' "$ART/ipad4k-inasm.log" | tail -3
