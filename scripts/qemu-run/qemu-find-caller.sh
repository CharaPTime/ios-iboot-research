#!/bin/bash
# 1) 静态找 0x9ff17c86 附近的函数，以及谁跳过来
ART=/mnt/e/iOS/iboot-build/artifacts
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== 0x9ff17c60 - 0x9ff17cb0 反汇编 =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x17c60)) --stop-address=$((0x17cb0)) "$IMG" | tail -25
echo
echo "== 谁跳/调用 0x9ff17c86（静态搜索） =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb "$IMG" > /tmp/iboot43.dis 2>/dev/null
grep -E '#0x9ff17c8[0-9a-f]' /tmp/iboot43.dis | head -20
echo
echo "== in_asm 日志里 0x9ff17c8 附近 =="
grep -n -B2 -A2 '9ff17c8' "$ART/patched1.log" | tail -20
