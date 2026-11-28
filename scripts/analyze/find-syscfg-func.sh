#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
echo "== strrefs 里的 SysCfg 相关 =="
grep -i 'syscfg' "$A/ghidra_strrefs.txt" | head -20
echo
echo "== 函数表里 syscfg 相关名字 =="
grep -i 'syscfg' "$A/ghidra_funcs.txt" | head
