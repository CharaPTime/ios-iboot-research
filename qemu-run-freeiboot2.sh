#!/usr/bin/env bash
# 在 ipad1 机器上跑 FreeiBoot（PC 由机器 init 设为 0）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial file:"$ART/fb-serial.txt" \
  -d unimp,in_asm -D "$ART/fb.log" 2> "$ART/fb-err.txt" || true

echo "串口: $(stat -c%s "$ART/fb-serial.txt" 2>/dev/null) bytes"
echo "--- 串口内容 ---"
head -c 500 "$ART/fb-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a4-unimp' "$ART/fb.log" 2>/dev/null || echo 0)  翻译块: $(grep -c '^IN:' "$ART/fb.log" 2>/dev/null || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fb.log" 2>/dev/null | tail -10
echo "== stderr =="
head -5 "$ART/fb-err.txt" 2>/dev/null
