#!/bin/bash
# symbolize.sh —— 一条命令：解密 9.x iBoot -> 与 iOS 9 源码对象做 k-gram 匹配 -> 出符号表
#
# 用法:
#   symbolize.sh <iBoot.img3> <key_hex> <iv_hex>     # 从 IPSW 的加密 img3 开始
#   symbolize.sh --decrypted <iBoot.bin>             # 已有解密镜像
#
# 会分别在 ARM / Thumb 两种解码模式下匹配，逐函数取更优结果。
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"
OBJ="$HOME/iboot/build-fw/build/ipad2-LLB-DEBUG"
TAG=iBoot9

if [ "$1" = "--decrypted" ]; then
  BIN="$2"
else
  if [ $# -ne 3 ]; then sed -n '2,10p' "$0"; exit 1; fi
  IMG3="$1"; KEY="$2"; IV="$3"
  BIN="$HOME/ipsw/x/$(basename "$IMG3").payload"
  python3 /mnt/e/iOS/iboot-build/decrypt-iboot.py "$IMG3" "$KEY" "$IV" "$BIN"
fi

echo "== k-gram matching (arm + thumb, take best per symbol) =="
for mode in arm thumb; do
  python3 /mnt/e/iOS/iboot-build/sym-match.py "$BIN" "$mode" "$OBJ" "/tmp/${TAG}-$mode.csv" 0x9FF00000 | tail -1
done

python3 - "$ART" "$TAG" <<'PY'
import csv, os, sys
art, tag = sys.argv[1], sys.argv[2]
best = {}
for mode in ('arm', 'thumb'):
    for r in csv.DictReader(open(f'/tmp/{tag}-{mode}.csv')):
        cur = best.get(r['symbol'])
        score = float(r['score'] or 0)
        if cur is None or score > float(cur['score'] or 0):
            best[r['symbol']] = r
rows = sorted(best.values(), key=lambda r: r['symbol'])
out = os.path.join(art, f'{tag}.symbols.csv')
with open(out, 'w', newline='') as f:
    w = csv.DictWriter(f, fieldnames=['symbol', 'object', 'insns', 'file_offset', 'va', 'score', 'matched_insns'])
    w.writeheader(); w.writerows(rows)
hits = [r for r in rows if r['va'] != '-']
gh = os.path.join(art, f'{tag}.ghidra.txt')
with open(gh, 'w') as f:
    for r in sorted(hits, key=lambda r: int(r['va'], 16)):
        f.write('%s %s\n' % (r['va'], r['symbol'].lstrip('_')))
print(f'functions={len(rows)} matched={len(hits)} ({100*len(hits)/max(len(rows),1):.1f}%)')
print(f'  {out}')
print(f'  {gh}')
PY
