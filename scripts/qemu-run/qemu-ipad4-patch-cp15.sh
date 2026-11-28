#!/bin/bash
# 把 iPad 4 iBoot 里 QEMU cortex-a9 不认的 IMPDEF CP15 访问打掉：
#   0x9ff2067c  mcr p15,1,r2,c15,c2,0   -> nop.w
#   0x9ff20688  mrc p15,1,r0,c15,c2,4   -> movs r0,#0 ; nop
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts

python3 - <<'PY'
src = '/home/dev/ipsw/ipad4/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = bytearray(open(src, 'rb').read())
for off in (0x2067c, 0x20688):
    print(f'0x{0x9FF00000+off:x}: {data[off:off+4].hex()}')
# nop.w = F3AF 8000
data[0x2067c:0x20680] = bytes.fromhex('f3af8000')
# movs r0,#0 (2000) ; nop (bf00)
data[0x20688:0x2068c] = bytes.fromhex('2000bf00')
open(dst, 'wb').write(data)
print('wrote', dst)
PY

timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4b-serial.txt" \
  -d unimp -D "$ART/ipad4b.log" 2> "$ART/ipad4b-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4b-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/ipad4b-serial.txt" | cat -v; echo
echo "MMIO 行数: $(grep -c 'a5-' "$ART/ipad4b.log" 2>/dev/null)"
echo "== 访问最多的地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/ipad4b.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -12
echo "== 尾部 =="
tail -5 "$ART/ipad4b.log" 2>/dev/null
