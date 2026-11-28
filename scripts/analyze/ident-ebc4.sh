#!/bin/bash
python3 - <<'PY'
PATH = '/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt'
funcs = []
for line in open(PATH):
    line=line.strip()
    if not line or line.startswith('#'): continue
    p=line.split()
    if len(p)>=4: funcs.append((int(p[0],16),p[1],int(p[2]),int(p[3])))
for t in (0x9ff0ebc4, 0x9ff18868):
    hit=None
    for a,n,s,c in funcs:
        if a <= t < a+max(s,4):
            if hit is None or a>hit[0]: hit=(a,n,s,c)
    print(f'0x{t:08x} -> ' + (f'0x{hit[0]:08x} {hit[1]} size={hit[2]} callers={hit[3]}' if hit else '<未识别>'))
PY
echo
echo "== 最后的 MMIO 访问 =="
A=/mnt/e/iOS/iboot-build/artifacts
tail -6 "$A/step-iBoot_nobss_wait2.bin.log"
