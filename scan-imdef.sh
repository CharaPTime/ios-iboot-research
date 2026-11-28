#!/bin/bash
# 统计 iPad 4 iBoot 里所有 "p15, opc1=1" 的实现定义协处理器访问（AMC/L2 配置）
IMG="$HOME/ipsw/ipad4/iBoot.bin"
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb "$IMG" > /tmp/ipad4.dis 2>/dev/null
echo "== mcr/mrc p15, 1 (opc1=1) =="
grep -nE '(mcr|mrc)\s+15, 1,' /tmp/ipad4.dis | head -20
echo "总数: $(grep -cE '(mcr|mrc)\s+15, 1,' /tmp/ipad4.dis)"
echo
echo "== 其它 p15 访问统计 =="
grep -oE '(mcr|mrc)\s+15, [0-9]+' /tmp/ipad4.dis | sort | uniq -c | sort -rn
