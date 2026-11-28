#!/bin/bash
# 实验：把 0x9ff092a2 的 beq（NULL 指针轮询的退出条件）改成 nop，
# 看 iBoot 会不会继续往下走（相当于"跳过设备树等待"的最小补丁）
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
BASE=0x9FF00000
SRC=/mnt/e/iOS/qemu-a5/iBoot_patched.bin
DST="$ART/iBoot_dtskip.bin"

python3 - "$SRC" "$DST" <<'PY'
import sys
base, src, dst = 0x9FF00000, sys.argv[1], sys.argv[2]
data = bytearray(open(src, 'rb').read())
for addr in (0x9ff092a2,):           # beq 0x9ff092ba -> nop
    off = addr - base
    print('patch 0x%x: %s -> 00bf' % (addr, data[off:off+2].hex()))
    data[off:off+2] = bytes.fromhex('00bf')
open(dst, 'wb').write(data)
print('wrote', dst, len(data))
PY

timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$DST",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/dtskip-serial.txt" \
  -d unimp,in_asm -D "$ART/dtskip.log" 2> "$ART/dtskip-err.txt"
echo "exit=$?"
echo "串口: $(stat -c%s "$ART/dtskip-serial.txt") bytes"; head -c 200 "$ART/dtskip-serial.txt" | cat -v; echo
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/dtskip.log" | tail -10
echo "== MMIO 行数: $(grep -c 'a5-' "$ART/dtskip.log") =="
