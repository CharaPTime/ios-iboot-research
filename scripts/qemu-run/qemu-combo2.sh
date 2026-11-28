#!/usr/bin/env bash
# 组合 2：patched iBoot + 入口注册 + lookup trampoline + 假 NAND
set -e
ART=/mnt/e/iOS/iboot-build/artifacts

python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_rsa_debug.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_combo2.bin'
d = bytearray(open(src,'rb').read())
# 1) 入口: main -> 我们的 hook
struct.pack_into('<I', d, 0x30c, 0x81202001)
# 2) lookup_blockdev(0x9ff1b964) -> trampoline(0x81200001)
off = 0x1b964
print('lookup before:', d[off:off+8].hex())
d[off:off+8] = struct.pack('<HHI', 0x4800, 0x4700, 0x81200001)
print('lookup after :', d[off:off+8].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_combo2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/combo2-serial.txt" \
  -d unimp,in_asm -D "$ART/combo2.log" 2> "$ART/combo2-err.txt" || true

echo "串口: $(stat -c%s "$ART/combo2-serial.txt" 2>/dev/null) bytes"
head -c 400 "$ART/combo2-serial.txt" 2>/dev/null | cat -v
echo
echo "MMIO: $(grep -c 'a5-' "$ART/combo2.log")  翻译块: $(grep -c '^IN:' "$ART/combo2.log")"
echo "读桩: $(grep -c '0x812002' "$ART/combo2.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/combo2.log" | tail -8
