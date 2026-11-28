#!/usr/bin/env bash
# 用打过 rsa+debug 的 iPad 4 iBoot 在 -M ipad4 上跑
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_rsa_debug.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4-rsa-serial.txt" \
  -d unimp,in_asm,int -D "$ART/ipad4-rsa.log" 2> "$ART/ipad4-rsa-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4-rsa-serial.txt" 2>/dev/null) bytes"
head -c 400 "$ART/ipad4-rsa-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4-rsa.log")  翻译块: $(grep -c '^IN:' "$ART/ipad4-rsa.log")"
echo "异常: $(grep -c 'Taking exception' "$ART/ipad4-rsa.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-rsa.log" | tail -8
