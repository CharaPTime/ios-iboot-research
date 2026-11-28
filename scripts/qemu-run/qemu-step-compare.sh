#!/usr/bin/env bash
# 实验：nop 掉等待点 + 改进后的 FMI，看原版 iBoot 能走多远（不带假 blockdev/显示 hack）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
for img in "/mnt/e/iOS/ipad2-4.3/out/iBoot.bin" "$ART/iBoot_nobss_wait2.bin"; do
  name=$(basename "$img")
  echo "########## $name"
  timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
    -device loader,file="$img",addr=0x9FF00000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -display none -monitor none -serial none \
    -d unimp,in_asm -D "$ART/step-$name.log" 2>/dev/null || true
  echo "  MMIO: $(grep -c 'a5-' "$ART/step-$name.log")  FMI: $(grep -c 'a5-fmi' "$ART/step-$name.log")"
  echo "  FMC 命令: $(grep -c 'CMD 0x' "$ART/step-$name.log" || echo 0)"
  echo "  最后块: $(grep -E '^0x[0-9a-f]+:' "$ART/step-$name.log" | tail -1)"
done
