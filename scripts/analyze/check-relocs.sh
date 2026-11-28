#!/bin/bash
E=/mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot
echo "== 段表里的 rel/got/plt/dynamic =="
arm-none-eabi-readelf -S "$E" 2>/dev/null | grep -iE 'rel|got|plt|dynamic|\.text|\.data|\.bss' | head -20
echo
echo "== 重定位条目（前 20 条）=="
arm-none-eabi-readelf -r "$E" 2>/dev/null | head -20
echo
echo "== 重定位总数 =="
arm-none-eabi-readelf -r "$E" 2>/dev/null | grep -c 'R_ARM' || echo 0
