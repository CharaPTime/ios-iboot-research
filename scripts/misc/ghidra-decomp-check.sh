#!/bin/bash
set -e
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
ART=/mnt/e/iOS/iboot-build/artifacts

python3 - <<'PY'
import struct
IMG='/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
BASE=0x9FF00000
d=open(IMG,'rb').read()
for pool in (0x9ff00ea8, 0x9ff00eb8):
    v=struct.unpack_from('<I', d, pool-BASE)[0]
    print(f'pool 0x{pool:x} -> 0x{v:08x}')
    off=v-BASE
    if 0 <= off < len(d):
        w=struct.unpack_from('<II', d, off)
        print(f'   内容: {w[0]:08x} {w[1]:08x}')
PY

mkdir -p "$PROJ"
export JAVA_HOME="$JH" PATH="$JH/bin:$PATH"
export GHIDRA_DECOMP_ADDRS="9ff18c24"
export GHIDRA_DECOMP_OUT="$ART/ghidra_check.c"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" -processor "ARM:LE:32:v7" -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 -scriptPath "$SCRIPT_DIR" \
  -postScript DumpDecomp.java -deleteProject 2>&1 | grep -E 'decompiled|ERROR' | tail -2

echo "== FUN_9ff18c24 反编译 =="
head -60 "$ART/ghidra_check.c"
