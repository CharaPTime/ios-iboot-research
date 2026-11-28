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
export GHIDRA_DECOMP_ADDRS="9ff16844,9ff1bfa0,9ff1c064,9ff0dba8,9ff0dc48"
export GHIDRA_DECOMP_OUT="$ART/ghidra_syscfg.c"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" \
  -processor "ARM:LE:32:v7" \
  -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpDecomp.java \
  -deleteProject 2>&1 | grep -E 'decompiled|ERROR' | tail -3

echo "== FUN_9ff16844（syscfg 校验/解析）=="
sed -n '/FUN_9ff16844/,/^\/\/ =====/p' "$ART/ghidra_syscfg.c" | head -50
echo
echo "== FUN_9ff1bfa0（SysCfg- 相关）=="
sed -n '/FUN_9ff1bfa0/,/^\/\/ =====/p' "$ART/ghidra_syscfg.c" | head -40
