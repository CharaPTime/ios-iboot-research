#!/usr/bin/env bash
# 跑 ARM-only 版的 FreeiBoot
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cp "$HOME/FreeiBoot-master/ipad_1g_openiboot.bin" "$ART/ipad_1g_openiboot_arm.bin"
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot_arm.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial file:"$ART/arm-serial.txt" \
  -d unimp,in_asm -D "$ART/arm.log" 2> "$ART/arm-err.txt" || true

echo "串口: $(stat -c%s "$ART/arm-serial.txt" 2>/dev/null) bytes"
head -c 300 "$ART/arm-serial.txt" 2>/dev/null | cat -v
echo "翻译块: $(grep -c '^IN:' "$ART/arm.log" 2>/dev/null || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/arm.log" 2>/dev/null | tail -8
