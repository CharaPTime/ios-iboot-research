#!/usr/bin/env bash
# 之前只补了 MCR（写到 AMC 寄存器），MRC（读）没补 —— QEMU 日志里那句
#   "read access to unsupported AArch32 system register cp:15 opc1:1 crn:15 crm:2 opc2:4"
# 就是它。这里把 MCR 和 MRC 都补掉。
set -e
python3 - <<'PY'
import struct
src = '/home/dev/ipsw/ipad4/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = bytearray(open(src, 'rb').read())
base = 0x9FF00000

ARM_NOP = 0xE1A00000      # mov r0, r0
ARM_MOV0 = 0xE3A00000     # mov r0, #0

hits = []
for off in range(0, len(data) - 4, 4):
    w = struct.unpack_from('<I', data, off)[0]
    if (w & 0x0FF00F00) in (0x0E200F00, 0x0E300F00):   # MCR / MRC, cp15, opc1=1, CRn=15
        hits.append((off, w))

print(f'共 {len(hits)} 条:')
for off, w in hits:
    kind = 'MRC' if (w >> 20) & 1 else 'MCR'
    print(f'  0x{base+off:08x}  {w:08x}  {kind}')
    data[off:off+4] = struct.pack('<I', ARM_MOV0 if kind == 'MRC' else ARM_NOP)
open(dst, 'wb').write(data)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4i-serial.txt" \
  -d unimp -D "$ART/ipad4i.log" 2> "$ART/ipad4i-err.txt" || true

echo
echo "串口: $(stat -c%s "$ART/ipad4i-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/ipad4i-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4i.log" 2>/dev/null)"
echo "== 不支持的 CP15 访问 =="
grep -c 'unsupported AArch32 system register' "$ART/ipad4i-err.txt" || echo 0
echo "== 尾部 =="
tail -6 "$ART/ipad4i.log" 2>/dev/null
