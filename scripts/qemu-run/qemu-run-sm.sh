#!/bin/bash
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts

timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/sm-serial.txt" \
  -d unimp,in_asm -D "$ART/sm.log" 2> "$ART/sm-err.txt" || true
echo "串口: $(stat -c%s "$ART/sm-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/sm-serial.txt" | cat -v; echo
echo "MMIO 行数: $(grep -c 'a5-' "$ART/sm.log" 2>/dev/null)"
echo "== 访问最多的 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/sm.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -8
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/sm.log" | tail -10
