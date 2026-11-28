#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== tasks.c 结构 =="
grep -nE '^(void|static|int|error_t|task_t|TaskDescriptor)' tasks.c | head -25
echo
echo "== yield / StartTask / SwapTask 实现 =="
sed -n '/^void yield/,/^}/p' tasks.c | head -30
echo "---"
sed -n '/StartTask/,/^}/p' tasks.c | head -40
