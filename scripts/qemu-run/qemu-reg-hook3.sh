#!/usr/bin/env bash
# 用带 thumb 位（|1）的地址调用 register_blockdev
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/eh3.o entry_hook3.s
arm-none-eabi-objcopy -O binary -j .text /tmp/eh3.o /tmp/eh3.bin
echo "hook3: $(stat -c%s /tmp/eh3.bin) bytes"

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/reg3-serial.txt" \
  -d int,in_asm -D "$ART/reg3.log" 2> "$ART/reg3-err.txt" || true

echo "串口: $(stat -c%s "$ART/reg3-serial.txt") bytes"; head -c 200 "$ART/reg3-serial.txt" | cat -v; echo
echo "MMIO 行数: $(grep -c 'a5-' "$ART/reg3.log" || echo 0)"
echo "entry hook: $(grep -c '0x812020' "$ART/reg3.log" || echo 0)  read hook: $(grep -c '0x812002' "$ART/reg3.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/reg3.log" | tail -8
