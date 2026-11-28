#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== platform_init (0xeda8) 反汇编 =="
arm-none-eabi-objdump -d --start-address=0xeda8 --stop-address=0xee20 "$E" 2>/dev/null | tail -30
