#!/usr/bin/env bash
# 修正：__udivdi3 是 Thumb 代码，用 Thumb 指令打补丁（movs r0,#0; movs r1,#0; bx lr）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_rsa_debug_cp15.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot4_nodiv2.bin'
d = bytearray(open(src,'rb').read())
off = 0x34410
print('before:', d[off:off+6].hex())
d[off:off+2] = struct.pack('<H', 0x2000)   # movs r0, #0
d[off+2:off+4] = struct.pack('<H', 0x2100) # movs r1, #0
d[off+4:off+6] = struct.pack('<H', 0x4770) # bx lr
print('after :', d[off:off+6].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
timeout 12 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_nodiv2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ipad4-nodiv2-serial.txt" \
  -d unimp,in_asm,int -D "$ART/ipad4-nodiv2.log" 2> "$ART/ipad4-nodiv2-err.txt" || true

echo "串口: $(stat -c%s "$ART/ipad4-nodiv2-serial.txt" 2>/dev/null) bytes"
head -c 300 "$ART/ipad4-nodiv2-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/ipad4-nodiv2.log")  翻译块: $(grep -c '^IN:' "$ART/ipad4-nodiv2.log")"
echo "异常: $(grep -oE 'Taking exception [0-9]+ \[[^]]+\]' "$ART/ipad4-nodiv2.log" | sort | uniq -c | tr '\n' ' ')"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ipad4-nodiv2.log" | tail -8
