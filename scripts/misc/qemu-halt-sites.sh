#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
A=/mnt/e/iOS/iboot-build/artifacts
echo "== 调用点 1: 0x9ff0102a 附近 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0xff0)) --stop-address=$((0x1030)) "$IMG" | tail -20
echo
echo "== 调用点 2: 0x9ff01817c 附近 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x18160)) --stop-address=$((0x18190)) "$IMG" | tail -14
echo
echo "== 日志里这两个地址出现过吗 =="
for pat in 9ff01028 9ff0102a 9ff01817a 9ff01817c; do
  printf '%-12s ' "$pat"
  grep -c "$pat" "$A/patched1.log" 2>/dev/null || echo 0
done
