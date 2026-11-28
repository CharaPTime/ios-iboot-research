#!/bin/bash
IMG="$HOME/ipsw/ipad4/iBoot.bin"
echo "== 0x9ff205f0-0x9ff206d0（AMC 初始化块）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x205f0)) --stop-address=$((0x206d0)) "$IMG" | tail -45
