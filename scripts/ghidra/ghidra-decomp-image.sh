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
export GHIDRA_DECOMP_ADDRS="9ff1b5d4,9ff00aec,9ff0dba8,9ff0dc48"
export GHIDRA_DECOMP_OUT="$ART/ghidra_image.c"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" -processor "ARM:LE:32:v7" -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 -scriptPath "$SCRIPT_DIR" \
  -postScript DumpDecomp.java -deleteProject 2>&1 | grep -E 'decompiled|ERROR' | tail -2

echo "== FUN_9ff1b5d4（syscfg 之后）=="
sed -n '/FUN_9ff1b5d4/,/^\/\/ =====/p' "$ART/ghidra_image.c" | head -45
echo "== FUN_9ff00aec（用 nand_firmware）=="
sed -n '/FUN_9ff00aec/,/^\/\/ =====/p' "$ART/ghidra_image.c" | head -40
