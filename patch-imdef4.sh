#!/usr/bin/env bash
# 修正 nop.w 的字节序（Thumb-2 指令在内存里是 h2 在前）：
#   0xF3AF8000 -> 内存字节 00 80 AF F3
set -e
python3 - <<'PY'
import struct
src = '/home/dev/ipsw/ipad4/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
data = bytearray(open(src, 'rb').read())
base = 0x9FF00000

hits = []
for off in range(0, len(data) - 4, 2):
    w = struct.unpack_from('<I', data, off)[0]
    if (w & 0xFFEF0F00) == 0xEE2F0F00:
        hits.append((off, w))

print(f'补丁 {len(hits)} 条:')
for off, w in hits:
    is_read = (w >> 20) & 1
    if is_read:
        data[off:off+4] = bytes.fromhex('002000bf')     # movs r0,#0 ; nop
    else:
        data[off:off+4] = struct.pack('<I', 0xF3AF8000) # nop.w（正确字节序）
    print(f'  0x{base+off:08x} {"MRC" if is_read else "MCR"} -> {data[off:off+4].hex()}')
open(dst, 'wb').write(data)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4e-serial.txt" \
  -d unimp -D "$ART/ipad4e.log" 2> "$ART/ipad4e-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4e-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/ipad4e-serial.txt" | cat -v; echo
echo "MMIO 行数: $(grep -c 'a5-' "$ART/ipad4e.log" 2>/dev/null)"
echo "== 访问最多的地址 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/ipad4e.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -12
echo "== 尾部 =="
tail -5 "$ART/ipad4e.log" 2>/dev/null
