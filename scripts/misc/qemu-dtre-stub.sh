#!/bin/bash
# 用汇编器生成 dtre 桩，塞进 4.3 iBoot 的 cave（0x9FF38000），并把 0x9FF1C6FC 改成跳到桩
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/stub_dtre.o stub_dtre.s
arm-none-eabi-objcopy -O binary -j .text /tmp/stub_dtre.o /tmp/stub_dtre.bin
echo "stub size: $(stat -c%s /tmp/stub_dtre.bin) bytes"

python3 - <<'PY'
import struct
BASE = 0x9FF00000
ENTRY = 0x9FF1C6FC
CAVE  = 0x9FF38000
src = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_dtre.bin'
stub = open('/tmp/stub_dtre.bin', 'rb').read()

data = bytearray(open(src, 'rb').read())
if len(data) < CAVE - BASE:
    data.extend(b'\x00' * (CAVE - BASE - len(data)))
data[CAVE - BASE: CAVE - BASE + len(stub)] = stub

# entry: ldr r4,[pc,#0] ; bx r4 ; .word CAVE
entry = struct.pack('<HHI', 0x4C00, 0x4720, CAVE)
e = ENTRY - BASE
print('entry old:', data[e:e+8].hex())
data[e:e+8] = entry
open(dst, 'wb').write(data)
print('wrote', dst, len(data), 'bytes; entry ->', entry.hex())
PY

# 跑：DT 放在 0x9FF40000
cd "$HOME/qemu-8.2.0/build"
ART=/mnt/e/iOS/iboot-build/artifacts
DT=/mnt/e/iOS/ipad2-4.3/out/DeviceTree.dec
ls -l "$DT"

timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_dtre.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file="$DT",addr=0x9FF40000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/dtre-serial.txt" \
  -d unimp,in_asm -D "$ART/dtre.log" 2> "$ART/dtre-err.txt" || true
echo "串口: $(stat -c%s "$ART/dtre-serial.txt" 2>/dev/null) bytes"
echo "MMIO 行数: $(grep -c 'a5-' "$ART/dtre.log" 2>/dev/null)"
echo "== 最后 8 个执行块 =="
grep -E '^0x[0-9a-f]+:' "$ART/dtre.log" | tail -8
