#!/usr/bin/env bash
# iPad 4：rsa+debug 补丁 + CP15 NOP 补丁，然后跑
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
python3 /mnt/e/iOS/iboot-build/patch-cp15.py "$ART/iBoot4_rsa_debug.bin" "$ART/iBoot4_rsa_debug_cp15.bin"

cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_rsa_debug_cp15.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4-cp15-serial.txt" \
  -d unimp,in_asm,int -D "$ART/ipad4-cp15.log" 2> "$ART/ipad4-cp15-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4-cp15-serial.txt" 2>/dev/null) bytes"
head -c 300 "$ART/ipad4-cp15-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4-cp15.log")  翻译块: $(grep -c '^IN:' "$ART/ipad4-cp15.log")"
echo "异常: $(grep -oE 'Taking exception [0-9]+ \[[^]]+\]' "$ART/ipad4-cp15.log" | sort | uniq -c | tr '\n' ' ')"
echo "== 最后 6 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-cp15.log" | tail -6
