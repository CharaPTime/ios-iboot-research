#!/usr/bin/env bash
# 看它现在在等哪个寄存器位（加 unimp 日志）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d unimp -D "$ART/reg4.log" 2>/dev/null || true

echo "MMIO 行数: $(wc -l < "$ART/reg4.log")"
echo "== 访问最多 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/reg4.log" | awk '{print $2}' | sort | uniq -c | sort -rn | head -10
echo "== 尾部 =="
tail -6 "$ART/reg4.log"
