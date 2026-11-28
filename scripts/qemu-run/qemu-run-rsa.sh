#!/usr/bin/env bash
# 用打好 --rsa --debug 补丁的 iBoot 在 QEMU 里跑
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cp /tmp/iboot_patched.bin "$ART/iBoot_rsa_debug.bin"
ls -l "$ART/iBoot_rsa_debug.bin"

cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_rsa_debug.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/rsa-serial.txt" \
  -d unimp,in_asm -D "$ART/rsa.log" 2> "$ART/rsa-err.txt" || true

echo "串口: $(stat -c%s "$ART/rsa-serial.txt" 2>/dev/null) bytes"
echo "--- 串口内容 ---"
head -c 600 "$ART/rsa-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/rsa.log")  翻译块: $(grep -c '^IN:' "$ART/rsa.log")"
echo "UART 访问: $(grep -c '3250' "$ART/rsa.log" || echo 0)"
echo "== 最后 6 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/rsa.log" | tail -6
