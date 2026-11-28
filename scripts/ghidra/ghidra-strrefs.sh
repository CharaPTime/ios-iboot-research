#!/bin/bash
set -e
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
OUT=/mnt/e/iOS/iboot-build/artifacts/ghidra_strrefs.txt

mkdir -p "$PROJ"
export JAVA_HOME="$JH" PATH="$JH/bin:$PATH" GHIDRA_STR_OUT="$OUT"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -process "iBoot.bin" \
  -noanalysis \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpStrRefs.java 2>&1 | tail -8

echo "== 结果 =="
wc -l "$OUT" 2>/dev/null || echo "(无输出)"
echo "== 与 nand/boot-device 相关 =="
grep -iE 'nand|boot-device|boot-partition|ramdisk' "$OUT" 2>/dev/null | head -15
