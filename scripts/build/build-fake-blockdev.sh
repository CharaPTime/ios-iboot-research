#!/usr/bin/env bash
# 组装 NAND 桩，构造 blockdev 结构，验证 iBoot 能否在链表里看到 "nand0"
set -e
cd /mnt/e/iOS/iboot-build

arm-none-eabi-as -mthumb -o /tmp/nand_stub.o nand_stub.s
arm-none-eabi-objcopy -O binary -j .text /tmp/nand_stub.o /tmp/nand_stub.bin
SIZE=$(stat -c%s /tmp/nand_stub.bin)
echo "stub size = $SIZE bytes"
arm-none-eabi-objdump -d /tmp/nand_stub.o | head -20

python3 - <<'PY'
import struct, subprocess
stub = open('/tmp/nand_stub.bin', 'rb').read()

# 从 objdump 里取三个符号地址（相对 stub 起点）
out = subprocess.run(['arm-none-eabi-objdump', '-t', '/tmp/nand_stub.o'],
                     capture_output=True, text=True).stdout
syms = {}
for line in out.splitlines():
    parts = line.split()
    if len(parts) >= 6 and parts[-1] in ('_rb', '_rb_bytes', '_fail'):
        syms[parts[-1]] = int(parts[0], 16)
print('符号偏移:', {k: hex(v) for k, v in syms.items()})

CAVE = 0x9FF3D000
rb = CAVE + syms['_rb']
rb_bytes = CAVE + syms['_rb_bytes']
fail = CAVE + syms['_fail']

# struct blockdev（见 include/lib/blockdev.h）
def u32(v): return struct.pack('<I', v)
def u64(v): return struct.pack('<Q', v)

buf = bytearray()
buf += u32(0)                 # next
buf += u32(0)                 # flags
buf += u32(4096)              # block_size
buf += u32(4096)              # block_count
buf += u32(12)                # block_shift
buf += u64(4096 * 4096)       # total_len
buf += u32(1)                 # alignment
buf += u32(0)                 # alignment_shift
buf += u32(rb_bytes)          # read_hook
buf += u32(rb)                # read_block_hook
buf += u32(fail)              # write_hook
buf += u32(fail)              # write_block_hook
buf += u32(fail)              # erase_hook
name = b'nand0\x00'
buf += name + b'\x00' * (16 - len(name))
buf += u64(0)                 # protect_start
buf += u64(0)                 # protect_end
print('struct size =', len(buf))

open('/tmp/nand_struct.bin', 'wb').write(buf)
open('/tmp/nand_cave.bin', 'wb').write(stub)
print('cave @', hex(CAVE), 'entries: rb=%#x rb_bytes=%#x fail=%#x' % (rb, rb_bytes, fail))
PY

# 造一份假 NAND 数据（16 MiB 里的前 64 KiB）
python3 -c "open('/tmp/fake_nand.bin','wb').write(bytes(0x10000))"
