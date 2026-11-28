#!/bin/bash
# I2C 通了之后，看 iBoot 现在停在哪
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 6 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/qemu-a5/iBoot_patched.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/i2c-serial.txt" \
  -d in_asm -D "$ART/i2c-inasm.log" 2> "$ART/i2c-err.txt"
echo "exit=$?"
echo "串口: $(stat -c%s "$ART/i2c-serial.txt") bytes"; head -c 200 "$ART/i2c-serial.txt" | cat -v; echo
echo "== 最后 12 个翻译块 =="
grep -E '^0x[0-9a-f]+:' "$ART/i2c-inasm.log" | tail -12
echo
echo "== 日志行数: $(wc -l < "$ART/i2c-inasm.log") =="
