#!/bin/bash
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts

timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fmi-serial.txt" \
  -d unimp,in_asm -D "$ART/fmi.log" 2> "$ART/fmi-err.txt" || true
echo "串口: $(stat -c%s "$ART/fmi-serial.txt" 2>/dev/null) bytes"; head -c 400 "$ART/fmi-serial.txt" | cat -v; echo
echo "MMIO 总行数: $(grep -c 'a5-' "$ART/fmi.log")"
echo "FMI 访问: $(grep -c 'a5-fmi' "$ART/fmi.log")"
echo "FMI 命令: $(grep -c 'CMD 0x' "$ART/fmi.log")"
echo "== FMI 访问样本 =="
grep 'a5-fmi' "$ART/fmi.log" | head -20
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fmi.log" | tail -8
