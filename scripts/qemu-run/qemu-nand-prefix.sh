#!/usr/bin/env bash
# trampoline 改成匹配 "nand_" 前缀，这样 nand_firmware 和 nand_syscfg 都能拿到我们的设备
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/lk4.o lookup_nand_prefix.s
arm-none-eabi-objcopy -O binary -j .text /tmp/lk4.o /tmp/lk4.bin
echo "trampoline: $(stat -c%s /tmp/lk4.bin) bytes"

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev3.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/nand-serial.txt" \
  -d int,in_asm -D "$ART/nand.log" 2> "$ART/nand-err.txt" || true

echo "串口: $(stat -c%s "$ART/nand-serial.txt") bytes"; head -c 100 "$ART/nand-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/nand.log")"
echo "读桩: $(grep -c '0x812002' "$ART/nand.log" || echo 0)  trampoline: $(grep -c '0x812000' "$ART/nand.log" || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/nand.log" | tail -10
