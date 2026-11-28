#!/bin/bash
echo "== 0x9ff167c6 属于哪个函数 =="
python3 - <<'PY'
PATH = '/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt'
funcs = []
for line in open(PATH):
    line=line.strip()
    if not line or line.startswith('#'): continue
    p=line.split()
    if len(p)>=4: funcs.append((int(p[0],16),p[1],int(p[2]),int(p[3])))
t=0x9ff167c6; hit=None
for a,n,s,c in funcs:
    if a <= t < a+max(s,4):
        if hit is None or a>hit[0]: hit=(a,n,s,c)
print(f'0x{t:08x} -> ' + (f'0x{hit[0]:08x} {hit[1]} size={hit[2]} callers={hit[3]}' if hit else '<未识别>'))
if hit: open('/tmp/searchfunc.txt','w').write(hex(hit[0])[2:])
PY
echo
echo "== 反汇编 0x9ff16798 起（找函数入口）=="
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
dd if="$IMG" of=/tmp/f3.bin bs=1 skip=$((0x16798)) count=$((0x50)) status=none
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb /tmp/f3.bin 2>/dev/null | sed -n '7,30p'
