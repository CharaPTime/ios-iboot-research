#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 0x700-0x800 的符号 =="
arm-none-eabi-nm -n "$E" 2>/dev/null | awk '{a=strtonum("0x"$1); if (a>=0x700 && a<=0x800) print}'
echo
echo "== 谁调用 tasks_setup / tasks_run =="
arm-none-eabi-objdump -d "$E" 2>/dev/null | grep -E 'bl\s+(dab8|dcc0)' | head
echo
echo "== init.c 里的调用 =="
grep -nE 'tasks_setup|tasks_run|task_start' "$HOME/FreeiBoot-master/init.c" "$HOME/FreeiBoot-master/openiboot.c" 2>/dev/null | head
