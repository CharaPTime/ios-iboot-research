#!/bin/bash
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb "$IMG" > /tmp/ipad2full.dis 2>/dev/null
echo "== 调用 0x9ff09be0/be1 的地方（关机包装函数）=="
grep -nE 'bl\s+0x9be[01]|bl\s+0x9ff09be[01]' /tmp/ipad2full.dis | head -10
echo
echo "== 直接搜 be0 附近的 bl 目标 =="
grep -nE '#0x9ff09be' /tmp/ipad2full.dis | head -10
