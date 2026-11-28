#!/usr/bin/env bash
# 在跳过 .bss 清零的基础上，再把"等 NAND 控制器就绪"的 beq 改成 nop，看能否进入下一步
set -e
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobsszero.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobss_wait.bin'
d = bytearray(open(src, 'rb').read())
# 0x9ff1031a: beq 0x9ff102fc（等 [entry+0x4c] != 0）-> nop
off = 0x1031a
print('before:', d[off:off+2].hex())
d[off:off+2] = struct.pack('<H', 0xBF00)
print('after :', d[off:off+2].hex())
open(dst, 'wb').write(d)
print('wrote', dst)
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobss_wait.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_listhead.bin,addr=0x9FF3C000,force-raw=on \
  -device loader,file=/tmp/bdev_struct.bin,addr=0x9FF3D200,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3D300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fk2-serial.txt" \
  -d unimp,in_asm -D "$ART/fk2.log" 2> "$ART/fk2-err.txt" || true

echo "串口: $(stat -c%s "$ART/fk2-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/fk2-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fk2.log")  翻译块: $(grep -c '^IN:' "$ART/fk2.log")"
echo "== 最后 12 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fk2.log" | tail -12
