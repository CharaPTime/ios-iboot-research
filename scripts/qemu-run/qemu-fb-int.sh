#!/usr/bin/env bash
# 看 FreeiBoot 是否触发异常（-d int）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial none \
  -d int -D "$ART/fb-int.log" 2>/dev/null || true

echo "== 异常统计 =="
grep -oE 'Taking exception [0-9]+ \[[^]]+\]' "$ART/fb-int.log" | sort | uniq -c
echo
echo "== 最后 12 行 =="
tail -12 "$ART/fb-int.log"
