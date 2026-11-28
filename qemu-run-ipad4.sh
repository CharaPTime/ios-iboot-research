#!/bin/bash
# 第一次在 QEMU 里跑 iPad 4 的 iBoot
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
IMG="$HOME/ipsw/ipad4/iBoot.bin"
ls -l "$IMG"

for mem in 1024 512; do
  echo "== 试 -m $mem =="
  timeout 8 ./qemu-system-arm -M ipad4 -m "$mem" \
    -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -display none -monitor none -serial file:"$ART/ipad4-serial.txt" \
    -d unimp -D "$ART/ipad4.log" 2> "$ART/ipad4-err.txt"
  rc=$?
  echo "exit=$rc"
  if [ $rc -ne 1 ]; then break; fi
  head -3 "$ART/ipad4-err.txt"
done

echo "串口: $(stat -c%s "$ART/ipad4-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/ipad4-serial.txt" | cat -v; echo
echo "MMIO 行数: $(grep -c 'a5-' "$ART/ipad4.log" 2>/dev/null)"
echo "== 访问最多的地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/ipad4.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -12
echo "== 尾部 =="
tail -6 "$ART/ipad4.log" 2>/dev/null
