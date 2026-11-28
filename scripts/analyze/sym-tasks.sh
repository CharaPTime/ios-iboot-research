#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 任务相关符号 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | grep -iE 'task|yield|swap' | head -20
echo
echo "== 数据符号（任务表可能在这里）=="
arm-none-eabi-nm -n "$E" 2>/dev/null | grep -iE ' [dDbB] ' | grep -iE 'task|thread|current' | head -10
