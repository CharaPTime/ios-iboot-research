#!/usr/bin/env bash
set -e
A=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 8 ./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$A/ipad_1g_openiboot_arm.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial none \
  -d int -D "$A/arm-int.log" 2>/dev/null || true
echo "== 异常 =="
grep -oE 'Taking exception [0-9]+ \[[^]]+\]' "$A/arm-int.log" | sort | uniq -c
echo "== 尾部 =="
tail -8 "$A/arm-int.log"
