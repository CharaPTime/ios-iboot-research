#!/usr/bin/env bash
# 用 mov lr,pc / bx r3 的调用方式重试（iBoot 自己的风格）
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/eh2.o entry_hook2.s
arm-none-eabi-objcopy -O binary -j .text /tmp/eh2.o /tmp/eh2.bin
echo "hook2: $(stat -c%s /tmp/eh2.bin) bytes"

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh2.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/reg2-serial.txt" \
  -d int,in_asm -D "$ART/reg2.log" 2> "$ART/reg2-err.txt" || true

echo "串口: $(stat -c%s "$ART/reg2-serial.txt") bytes"; head -c 200 "$ART/reg2-serial.txt" | cat -v; echo
echo "Undefined: $(grep -c 'Undefined Instruction' "$ART/reg2.log" || echo 0)"
echo "MMIO 行数: $(grep -c 'a5-' "$ART/reg2.log" || echo 0)"
echo "entry hook: $(grep -c '0x812020' "$ART/reg2.log" || echo 0)  read hook: $(grep -c '0x812002' "$ART/reg2.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/reg2.log" | tail -8
