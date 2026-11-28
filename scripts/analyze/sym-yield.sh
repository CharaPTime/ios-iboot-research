#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== yield / task_yield / SwapTask / StartTask 的地址 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | grep -wE 'yield|task_yield|SwapTask|StartTask|tasks_run|task_start|tasks_setup' 
