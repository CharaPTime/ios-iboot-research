#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 0x00 - 0x140 反汇编（入口/重定位/向量表）=="
arm-none-eabi-objdump -d --start-address=0x0 --stop-address=0x140 "$E" 2>/dev/null | tail -60
