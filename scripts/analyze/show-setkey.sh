#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== 定义 =="
sed -n '2088,2105p' plat-a4/h2fmi.c
echo
echo "== 头文件声明 =="
grep -n "h2fmi_set_key" plat-a4/includes/h2fmi.h includes/*.h 2>/dev/null | head
grep -rn "h2fmi_set_key" --include="*.h" . | head
