#!/usr/bin/env bash
# 修复 trampoline 忘存 r4 的 bug，重建并重跑
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/lk2.o lookup_hook2.s
arm-none-eabi-objcopy -O binary -j .text /tmp/lk2.o /tmp/lk2.bin
echo "trampoline: $(stat -c%s /tmp/lk2.bin) bytes"

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_zero.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/safe_cave.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/lk2.bin,addr=0x9FF3E300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/lk2-serial.txt" \
  -d int,in_asm -D "$ART/lk2.log" 2> "$ART/lk2-err.txt" || true

echo "串口: $(stat -c%s "$ART/lk2-serial.txt") bytes"
echo "Undefined Instruction: $(grep -c 'Undefined Instruction' "$ART/lk2.log" || echo 0)"
echo "IRQ: $(grep -c 'Taking exception 5' "$ART/lk2.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/lk2.log" | tail -8
