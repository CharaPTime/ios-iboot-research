#!/usr/bin/env bash
# 把结构体"填满安全值"：所有可能是函数指针的偏移都指向 fail 桩，避免跳到坏地址
set -e

python3 - <<'PY'
import struct, subprocess

stub = open('/tmp/bdev_stub.bin', 'rb').read()
out = subprocess.run(['arm-none-eabi-objdump', '-t', '/tmp/bdev.o'],
                     capture_output=True, text=True).stdout
syms = {}
for line in out.splitlines():
    p = line.split()
    if len(p) >= 6 and p[-1] in ('_rb', '_fail'):
        syms[p[-1]] = int(p[0], 16)

STUB_BASE = 0x9FF3E200
rb   = STUB_BASE + syms['_rb']
fail = STUB_BASE + syms['_fail']
STRUCT = 0x9FF3E100

def u32(v): return struct.pack('<I', v)

buf = bytearray(0x100)
def put(off, data): buf[off:off+len(data)] = data

put(0x00, u32(0))        # next
put(0x08, u32(0x200))    # block_size
put(0x0C, u32(0x4000))   # block_count
put(0x10, u32(9))        # block_shift = 9
put(0x1C, u32(rb))       # read_hook（唯一真实实现）
# 其它所有 4 字节对齐的位置都填 fail 桩，防止坏跳转
for off in range(0x04, 0x100, 4):
    if off in (0x08, 0x0C, 0x10, 0x1C, 0x30):
        continue
    if 0x30 <= off < 0x40:   # name 区
        continue
    put(off, u32(fail))
name = b'nand_firmware\x00'
put(0x30, name + b'\x00' * (16 - len(name)))
open('/tmp/bdev_struct3.bin','wb').write(buf)
print('struct3: 0x100 bytes, read_hook@0x1c=%#x, name@0x30, else fail=%#x' % (rb, fail))
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct3.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fk5-serial.txt" \
  -d unimp,in_asm -D "$ART/fk5.log" 2> "$ART/fk5-err.txt" || true

echo "串口: $(stat -c%s "$ART/fk5-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/fk5-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fk5.log")  翻译块: $(grep -c '^IN:' "$ART/fk5.log")"
echo "桩执行次数: $(grep -c '0x9ff3e2' "$ART/fk5.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fk5.log" | tail -8
