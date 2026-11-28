#!/bin/bash
# AIC 节拍中断上线后：跑 dtskip 镜像，看 wfi 是否能被唤醒、iBoot 是否继续推进
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
IMG="$ART/iBoot_dtskip.bin"

timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/tick-serial.txt" \
  -d unimp,in_asm -D "$ART/tick.log" 2> "$ART/tick-err.txt"
echo "exit=$? (124=timeout)"
echo "串口: $(stat -c%s "$ART/tick-serial.txt") bytes"; head -c 200 "$ART/tick-serial.txt" | cat -v; echo
echo "== 定时器中断次数 =="
grep -c 'timer expired' "$ART/tick.log"
echo "== IACK 次数 =="
grep -c 'IACK ->' "$ART/tick.log"
echo "== MMIO 行数 =="
grep -c 'a5-' "$ART/tick.log"
echo "== 最后 10 个执行块 =="
grep -E '^0x[0-9a-f]+:' "$ART/tick.log" | tail -10
