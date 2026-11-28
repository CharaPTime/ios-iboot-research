#!/bin/bash
set -e
echo "== 找 JDK 目录 =="
ls -d /usr/lib/jvm/* 2>/dev/null
JH=$(ls -d /usr/lib/jvm/java-17-openjdk-amd64 2>/dev/null | head -1)
echo "JAVA_HOME 候选: ${JH:-<无>}"
[ -z "$JH" ] && { echo "没有 JDK"; exit 1; }

GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
OUT=/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt

mkdir -p "$PROJ"
export JAVA_HOME="$JH"
export GHIDRA_DUMP_OUT="$OUT"
export PATH="$JH/bin:$PATH"

"$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" \
  -processor "ARM:LE:32:v7" \
  -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpFuncs.java \
  -deleteProject 2>&1 | tail -30

echo
echo "== 导出结果 =="
if [ -f "$OUT" ]; then
  head -3 "$OUT"
  echo "函数总数: $(($(wc -l < "$OUT") - 1))"
else
  echo "(没有导出文件)"
fi
