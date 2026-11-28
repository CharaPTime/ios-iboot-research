#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== halt(1) 调用点之前 0x9ff18120-0x9ff18190 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x18120)) --stop-address=$((0x18190)) "$IMG" | tail -30
echo
echo "== 0x9ff1dad8 是什么（看它引用的字符串）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x1dad8)) --stop-address=$((0x1db40)) "$IMG" | tail -26
echo
echo "== 该函数里 ldr 的立即数（可能是字符串地址）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x1dad8)) --stop-address=$((0x1db80)) "$IMG" | grep -E 'ldr\s+r[0-9]+, \[pc' | head -6
