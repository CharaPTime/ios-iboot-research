#!/usr/bin/env bash
# 把两处"等控制器就绪"的 beq 都 nop 掉（0x9ff1031a 与 0x9ff1020c）
set -e
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobsszero.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobss_wait2.bin'
d = bytearray(open(src, 'rb').read())
for off in (0x1031a, 0x1020c):
    print(f'0x9ff{off:05x}: {d[off:off+2].hex()} -> 00bf')
    d[off:off+2] = struct.pack('<H', 0xBF00)
open(dst, 'wb').write(d)
print('wrote', dst)
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobss_wait2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_listhead.bin,addr=0x9FF3C000,force-raw=on \
  -device loader,file=/tmp/bdev_struct.bin,addr=0x9FF3D200,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3D300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fk3-serial.txt" \
  -d unimp,in_asm -D "$ART/fk3.log" 2> "$ART/fk3-err.txt" || true

echo "串口: $(stat -c%s "$ART/fk3-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/fk3-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fk3.log")  翻译块: $(grep -c '^IN:' "$ART/fk3.log")"
echo "== 最后 12 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fk3.log" | tail -12
