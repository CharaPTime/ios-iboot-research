#!/usr/bin/env bash
# 跑 iPad 4，抓"谁写了 PMGR 复位寄存器"
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_rsa_debug_cp15.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d unimp -D "$ART/pc-reset.log" 2>/dev/null || true

echo "== PMGR 复位写入现场 =="
grep 'PMGR-RESET384' "$ART/pc-reset.log" | head -5
echo "命中次数: $(grep -c 'PMGR-RESET384' "$ART/pc-reset.log" || echo 0)"
echo
echo "== 紧随其后的几条 MMIO =="
grep -n 'PMGR-RESET384' "$ART/pc-reset.log" | head -1 | cut -d: -f1 | while read n; do
  sed -n "$((n-6)),$((n+6))p" "$ART/pc-reset.log"
done
