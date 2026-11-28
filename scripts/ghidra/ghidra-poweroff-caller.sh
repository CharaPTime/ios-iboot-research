#!/bin/bash
set -e
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
ART=/mnt/e/iOS/iboot-build/artifacts

echo "== 谁调用 poweroff 包装函数 =="
python3 - <<'PY'
PATH = '/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt'
funcs = []
for line in open(PATH):
    line = line.strip()
    if not line or line.startswith('#'): continue
    p = line.split()
    if len(p) >= 4: funcs.append((int(p[0],16), p[1], int(p[2]), int(p[3])))
t = 0x9ff16b8e
hit = None
for a,n,s,c in funcs:
    if a <= t < a + max(s,4):
        if hit is None or a > hit[0]: hit = (a,n,s,c)
print(f'0x{t:08x} -> ' + (f'0x{hit[0]:08x} {hit[1]} size={hit[2]} callers={hit[3]}' if hit else '<未识别>'))
open('/tmp/caller_addr.txt','w').write(hex(hit[0])[2:] if hit else '')
PY

ADDR=$(cat /tmp/caller_addr.txt)
[ -z "$ADDR" ] && { echo "没定位到调用者函数"; exit 1; }

mkdir -p "$PROJ"
export JAVA_HOME="$JH" PATH="$JH/bin:$PATH"
export GHIDRA_DECOMP_ADDRS="$ADDR"
export GHIDRA_DECOMP_OUT="$ART/ghidra_poweroff_caller.c"

timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" -processor "ARM:LE:32:v7" -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 -scriptPath "$SCRIPT_DIR" \
  -postScript DumpDecomp.java -deleteProject 2>&1 | grep -E 'decompiled|ERROR' | tail -2

echo "== 调用者反编译 =="
head -70 "$ART/ghidra_poweroff_caller.c"
