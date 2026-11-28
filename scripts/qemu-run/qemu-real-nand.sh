#!/usr/bin/env bash
# 用"更真实"的假 NAND 跑组合镜像
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_combo2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand_real.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/real-serial.txt" \
  -d unimp,in_asm -D "$ART/real.log" 2> "$ART/real-err.txt" || true

echo "串口: $(stat -c%s "$ART/real-serial.txt" 2>/dev/null) bytes"
head -c 300 "$ART/real-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/real.log")  翻译块: $(grep -c '^IN:' "$ART/real.log")"
echo "读桩: $(grep -c '0x812002' "$ART/real.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/real.log" | tail -8
