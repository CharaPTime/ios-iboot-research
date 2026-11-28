#!/usr/bin/env bash
# 跑 DSIM 状态机版本
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fsm-serial.txt" \
  -d unimp,in_asm -D "$ART/fsm.log" 2> "$ART/fsm-err.txt" || true

echo "串口: $(stat -c%s "$ART/fsm-serial.txt") bytes"; head -c 100 "$ART/fsm-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fsm.log")  DSIM: $(grep -c 'a5-dsim' "$ART/fsm.log")"
echo "== 最后 12 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fsm.log" | tail -12
