#!/usr/bin/env bash
# 跑原版 iBoot，看它 unmask 了哪些中断源
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d unimp -D "$ART/mask.log" 2>/dev/null || true

echo "== 被 unmask 的中断源 =="
grep 'UNMASK src' "$ART/mask.log" | sort | uniq -c | sort -k3 -n | head -30
echo
echo "总数: $(grep -c 'UNMASK src' "$ART/mask.log" || echo 0)"
