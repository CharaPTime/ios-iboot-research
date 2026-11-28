#!/usr/bin/env bash
# 方案 X 的第一步：让 panic() 直接返回（bx lr），不再停机 —— 看 iBoot 还能走多远
set -e
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_x.bin'
data = bytearray(open(src, 'rb').read())

# panic 包装函数在 0xbff21fd8（镜像内偏移 0x21fd8）：改成 bx lr
off = 0x21fd8
print('before:', data[off:off+4].hex())
data[off:off+2] = struct.pack('<H', 0x4770)   # bx lr
print('after :', data[off:off+4].hex())
open(dst, 'wb').write(data)
print('wrote', dst)
PY

cd "$HOME/qemu-8.2.0/build"
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_x.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/x-serial.txt" \
  -d unimp -D "$ART/x.log" 2> "$ART/x-err.txt" || true

echo "串口: $(stat -c%s "$ART/x-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/x-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/x.log" 2>/dev/null)"
echo "== 访问最多 =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/x.log" 2>/dev/null | awk '{print $2}' | sort | uniq -c | sort -rn | head -8
echo "== 尾部 =="
tail -6 "$ART/x.log" 2>/dev/null
