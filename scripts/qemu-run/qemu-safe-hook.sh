#!/usr/bin/env bash
# 用"安全桩"替换 read_hook：不写内存，只返回 len —— 判定异常是否由桩写坏内存引起
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/safe.o safe_hook.s
arm-none-eabi-objcopy -O binary -j .text /tmp/safe.o /tmp/safe_stub.bin
echo "safe stub: $(stat -c%s /tmp/safe_stub.bin) bytes"

python3 - <<'PY'
import struct, subprocess
stub = open('/tmp/safe_stub.bin','rb').read()
out = subprocess.run(['arm-none-eabi-objdump','-t','/tmp/safe.o'], capture_output=True, text=True).stdout
syms = {}
for line in out.splitlines():
    p = line.split()
    if len(p) >= 6 and p[-1] in ('_rb_safe','_fail'):
        syms[p[-1]] = int(p[0], 16)
BASE = 0x9FF3E200
rb = BASE + syms['_rb_safe']
fail = BASE + syms['_fail']
print('safe=%#x fail=%#x' % (rb, fail))

def u32(v): return struct.pack('<I', v)
buf = bytearray(0x100)
def put(off, d): buf[off:off+len(d)] = d
put(0x00, u32(0)); put(0x08, u32(0x200)); put(0x0C, u32(0x4000)); put(0x10, u32(9))
put(0x1C, u32(rb))
for off in range(0x04, 0x100, 4):
    if off in (0x08,0x0C,0x10,0x1C) or 0x30 <= off < 0x40: continue
    put(off, u32(fail))
name = b'nand_firmware\x00'
put(0x30, name + b'\x00'*(16-len(name)))
open('/tmp/bdev_struct_safe.bin','wb').write(buf)
open('/tmp/safe_cave.bin','wb').write(stub)
print('struct_safe written')
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct_safe.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/safe_cave.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/lk_cave.bin,addr=0x9FF3E300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/safe-serial.txt" \
  -d int,in_asm -D "$ART/safe.log" 2> "$ART/safe-err.txt" || true

echo "串口: $(stat -c%s "$ART/safe-serial.txt" 2>/dev/null) bytes"
echo "== 异常统计（-d int）=="
grep -c 'Undefined Instruction' "$ART/safe.log" || echo 0
grep -c 'Taking exception 5 \[IRQ\]' "$ART/safe.log" || echo 0
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/safe.log" | tail -8
