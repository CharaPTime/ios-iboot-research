#!/bin/bash
# 用 Ghidra 分析 iPad 4 的 iBoot（基址 0x9FF00000）
set -e
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
ART=/mnt/e/iOS/iboot-build/artifacts
IMG="$ART/iBoot4_rsa_debug_cp15.bin"

mkdir -p "$PROJ"
export JAVA_HOME="$JH" PATH="$JH/bin:$PATH"
export GHIDRA_DUMP_OUT="$ART/ghidra4_funcs.txt"
export GHIDRA_STR_OUT="$ART/ghidra4_strrefs.txt"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad4 \
  -import "$IMG" -processor "ARM:LE:32:v7" -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 -scriptPath "$SCRIPT_DIR" \
  -postScript DumpFuncs.java -postScript DumpStrRefs.java \
  -deleteProject 2>&1 | grep -E 'DumpFuncs|DumpStrRefs|ERROR|succeeded' | tail -6

echo
echo "== 函数数 =="; tail -n +2 "$ART/ghidra4_funcs.txt" 2>/dev/null | wc -l
echo "== NAND/FTL 相关字符串 =="
grep -iE 'nand|ftl|vfl|ppn|syscfg|fil' "$ART/ghidra4_strrefs.txt" 2>/dev/null | head -20
