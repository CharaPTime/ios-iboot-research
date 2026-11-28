#!/bin/bash
set -e
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
ART=/mnt/e/iOS/iboot-build/artifacts

mkdir -p "$PROJ"
export JAVA_HOME="$JH" PATH="$JH/bin:$PATH"
export GHIDRA_DUMP_OUT="$ART/ghidra_funcs.txt"
export GHIDRA_STR_OUT="$ART/ghidra_strrefs.txt"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" \
  -processor "ARM:LE:32:v7" \
  -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpFuncs.java \
  -postScript DumpStrRefs.java \
  -deleteProject 2>&1 | grep -E 'DumpFuncs|DumpStrRefs|ERROR|succeeded' | tail -10

echo
echo "== 导出文件 =="
ls -l "$ART/ghidra_funcs.txt" "$ART/ghidra_strrefs.txt" 2>/dev/null
echo
echo "== nand / boot-device 相关引用 =="
grep -iE 'nand|boot-device|boot-partition|ramdisk' "$ART/ghidra_strrefs.txt" 2>/dev/null | head -20
