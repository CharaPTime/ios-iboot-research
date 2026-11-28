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
export GHIDRA_CALLER_TARGETS="9ff1c810,9ff16844"
export GHIDRA_CALLER_OUT="$ART/ghidra_callers.c"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" \
  -processor "ARM:LE:32:v7" \
  -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpCallersDecomp.java \
  -deleteProject 2>&1 | grep -E 'callers decompiled|ERROR' | tail -3

echo "== 调用者反编译 =="
grep -E '^// (=====|----)' "$ART/ghidra_callers.c" | head -20
echo
echo "== 出现 param+偏移 的行 =="
grep -oE '(param_[0-9]+|[a-zA-Z_0-9]+) \+ 0x[0-9a-f]+' "$ART/ghidra_callers.c" | sort | uniq -c | sort -rn | head -25
