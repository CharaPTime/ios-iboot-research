#!/usr/bin/env bash
# 关键修正：
#  1) 我们的结构不能放在 .bss 尾部（0x9FF3C000 之后是 iBoot 的堆，会被复用/清零）
#     -> 挪到 .bss 之外：0x9FF3E100（结构）/ 0x9FF3E200（桩）
#  2) 链表头会被清，干脆直接 patch lookup_blockdev(0x9ff1b964)：
#        ldr r0, =0x9FF3E100 ; bx lr
set -e

python3 - <<'PY'
import struct, subprocess

# --- 重新构造结构（放到 0x9FF3E100）---
stub = open('/tmp/bdev_stub.bin', 'rb').read()
out = subprocess.run(['arm-none-eabi-objdump', '-t', '/tmp/bdev.o'],
                     capture_output=True, text=True).stdout
syms = {}
for line in out.splitlines():
    p = line.split()
    if len(p) >= 6 and p[-1] in ('_rb', '_fail'):
        syms[p[-1]] = int(p[0], 16)

STUB_BASE = 0x9FF3E200
rb = STUB_BASE + syms['_rb']
fail = STUB_BASE + syms['_fail']
STRUCT = 0x9FF3E100

def u32(v): return struct.pack('<I', v)

buf = bytearray(0x50)
def put(off, data): buf[off:off+len(data)] = data
put(0x00, u32(0))          # next = 0
put(0x08, u32(0x200))      # block_size
put(0x0C, u32(0x4000))     # block_count
put(0x1C, u32(rb))         # read_hook
put(0x20, u32(fail)); put(0x24, u32(fail)); put(0x28, u32(fail)); put(0x2C, u32(fail))
name = b'nand_firmware\x00'
put(0x30, name + b'\x00'*(16-len(name)))
open('/tmp/bdev_struct2.bin','wb').write(buf)

# --- patch lookup_blockdev ---
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobss_wait2.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_fakebdev.bin'
d = bytearray(open(src,'rb').read())
off = 0x1b964
print('lookup before:', d[off:off+8].hex())
patch = struct.pack('<HHI', 0x4800, 0x4770, STRUCT)   # ldr r0,[pc,#0]; bx lr; .word STRUCT
d[off:off+len(patch)] = patch
print('lookup after :', d[off:off+len(patch)].hex())
open(dst,'wb').write(d)
print('wrote', dst, 'struct@%#x rb=%#x fail=%#x' % (STRUCT, rb, fail))
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct2.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fk4-serial.txt" \
  -d unimp,in_asm -D "$ART/fk4.log" 2> "$ART/fk4-err.txt" || true

echo "串口: $(stat -c%s "$ART/fk4-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/fk4-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fk4.log")  翻译块: $(grep -c '^IN:' "$ART/fk4.log")"
echo "== 桩是否被执行（0x9ff3e2xx）=="
grep -c '0x9ff3e2' "$ART/fk4.log" || true
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fk4.log" | tail -10
