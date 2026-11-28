#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== callers of 0x17c78 (halt 函数入口) =="
grep -nE 'bl\s+0x17c78|b\s+0x17c78|#0x17c78' /tmp/iboot43.dis | head -10
echo
echo "== 0x9ff00a84 附近（halt 里第一个 bl 目标）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0xa80)) --stop-address=$((0xac0)) "$IMG" | tail -18
echo
echo "== 0x9ff01304 附近（halt 里第二个 bl 目标）=="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=$((0x1300)) --stop-address=$((0x1320)) "$IMG" | tail -12
