#!/usr/bin/env bash
# 关键修正：这段代码是 **ARM 模式**（CPSR T=0），不是 Thumb！
# 所以 nop 要用 ARM 的 0xE1A00000（mov r0,r0），读改写 0xE3A00000（mov r0,#0）。
set -e
python3 - <<'PY'
import struct
src = '/home/dev/ipsw/ipad4/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = bytearray(open(src, 'rb').read())
base = 0x9FF00000

# ARM: mcr/mrc p15, opc1=1, CRn=15, coproc=15
# 掩码：cond(31:28)任意, 1110(27:24), opc1=001(23:21), L(20), CRn=1111(19:16), Rt, coproc=1111(11:8), ...
ARM_NOP = 0xE1A00000      # mov r0, r0
ARM_MOV0 = 0xE3A00000     # mov r0, #0

hits = []
for off in range(0, len(data) - 4, 4):
    w = struct.unpack_from('<I', data, off)[0]
    if (w & 0x0FF00F00) == 0x0E200F00:
        hits.append((off, w))

print(f'ARM 模式下找到 {len(hits)} 条 IMPDEF:')
for off, w in hits:
    kind = 'MRC' if (w >> 20) & 1 else 'MCR'
    print(f'  0x{base+off:08x}  {w:08x}  {kind}')

for off, w in hits:
    data[off:off+4] = struct.pack('<I', ARM_MOV0 if (w >> 20) & 1 else ARM_NOP)
open(dst, 'wb').write(data)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4f-serial.txt" \
  -d unimp -D "$ART/ipad4f.log" 2> "$ART/ipad4f-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4f-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/ipad4f-serial.txt" | cat -v; echo
echo "MMIO 行数: $(grep -c 'a5-' "$ART/ipad4f.log" 2>/dev/null)"
echo "== 访问最多的地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/ipad4f.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -12
echo "== 尾部 =="
tail -5 "$ART/ipad4f.log" 2>/dev/null
