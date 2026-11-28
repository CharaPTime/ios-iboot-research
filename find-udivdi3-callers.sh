#!/bin/bash
IMG=/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin
echo "== 0x343c0-0x34420（找 __udivdi3 入口）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x343c0)) --stop-address=$((0x34420)) "$IMG" 2>/dev/null | tail -24
echo
echo "== 全镜像里跳到 0x344xx 的 bl（候选调用者）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb "$IMG" 2>/dev/null > /tmp/ipad4full.dis
grep -nE "bl\s+0x344[0-9a-f]{2}" /tmp/ipad4full.dis | head -20
