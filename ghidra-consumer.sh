#!/bin/bash
set -e
python3 - <<'PY'
PATH = '/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt'
funcs = []
for line in open(PATH):
    line = line.strip()
    if not line or line.startswith('#'): continue
    p = line.split()
    if len(p) >= 4: funcs.append((int(p[0],16), p[1], int(p[2]), int(p[3])))
for t in (0x9ff167a4, 0x9ff167e4):
    hit=None
    for a,n,s,c in funcs:
        if a <= t < a+max(s,4):
            if hit is None or a>hit[0]: hit=(a,n,s,c)
    print(f'0x{t:08x} -> ' + (f'0x{hit[0]:08x} {hit[1]} size={hit[2]}' if hit else '<未识别>'))
    if hit: open('/tmp/consumer.txt','a').write(hex(hit[0])[2:]+'\n')
PY
ADDR=$(sort -u /tmp/consumer.txt | head -1)
echo "反编译 $ADDR"
JH=/usr/lib/jvm/java-21-openjdk-amd64
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"; PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin; SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
ART=/mnt/e/iOS/iboot-build/artifacts
export JAVA_HOME="$JH" PATH="$JH/bin:$PATH"
export GHIDRA_DECOMP_ADDRS="$ADDR"
export GHIDRA_DECOMP_OUT="$ART/ghidra_consumer.c"
timeout 1800 "$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" -processor "ARM:LE:32:v7" -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 -scriptPath "$SCRIPT_DIR" \
  -postScript DumpDecomp.java -deleteProject 2>&1 | grep -E 'decompiled|ERROR' | tail -2
echo "== 反编译结果 =="
head -80 "$ART/ghidra_consumer.c"
