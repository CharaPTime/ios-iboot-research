#!/usr/bin/env bash
# 逐个尝试把 FMI 接到 AIC 源 28..34，看哪个能推进启动
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"

for n in 28 29 30 31 32 33 34; do
  A5_FMI_IRQ=$n timeout 6 ./qemu-system-arm -M ipad2 -m 512 \
    -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -display none -monitor none -serial none \
    -d unimp,in_asm -D "$ART/irq-$n.log" 2>/dev/null || true
  mmio=$(grep -c 'a5-' "$ART/irq-$n.log" || echo 0)
  last=$(grep -E '^0x[0-9a-f]+:' "$ART/irq-$n.log" | tail -1 | awk '{print $1}')
  echo "src=$n  MMIO=$mmio  最后块=$last"
done
