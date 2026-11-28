#!/bin/bash
set -e
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
OUT=/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt

mkdir -p "$PROJ"
export JAVA_HOME="$JH"
export GHIDRA_DUMP_OUT="$OUT"
export PATH="$JH/bin:$PATH"

timeout 1500 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" \
  -processor "ARM:LE:32:v7" \
  -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpFuncs.java \
  -deleteProject 2>&1 | tail -25

echo
echo "== 导出结果 =="
if [ -f "$OUT" ]; then
  head -3 "$OUT"
  echo "函数总数: $(($(wc -l < "$OUT") - 1))"
else
  echo "(没有导出文件)"
fi
