#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 调用 platform_init 的位置 =="
arm-none-eabi-objdump -d "$E" 2>/dev/null | grep -E 'bl\s+eda8' | head
echo
echo "== 主流程相关符号 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | grep -wE 'main|openiboot|init|platform_init|device_init|images_init|nand_init|vfl_init|ftl_init|bdev_init' | head -20
