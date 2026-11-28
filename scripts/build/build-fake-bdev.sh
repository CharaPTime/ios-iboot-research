#!/usr/bin/env bash
# 组装 read_hook 桩 + 构造 blockdev（name@0x30, read_hook@0x1C）+ 假 syscfg
set -e
cd /mnt/e/iOS/iboot-build

arm-none-eabi-as -mthumb -o /tmp/bdev.o bdev_hook.s
arm-none-eabi-objcopy -O binary -j .text /tmp/bdev.o /tmp/bdev_stub.bin
echo "stub: $(stat -c%s /tmp/bdev_stub.bin) bytes"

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

STUB_BASE = 0x9FF3D300
rb = STUB_BASE + syms['_rb']
fail = STUB_BASE + syms['_fail']
print('stub @%#x  rb=%#x fail=%#x' % (STUB_BASE, rb, fail))

def u32(v): return struct.pack('<I', v)
def u64(v): return struct.pack('<Q', v)

# blockdev：next@0, block_size@8, block_count@12, read_hook@0x1C, name@0x30
buf = bytearray(0x50)
def put(off, data): buf[off:off+len(data)] = data

put(0x00, u32(0))            # next
put(0x08, u32(0x200))        # block_size = 512
put(0x0C, u32(0x4000))       # block_count = 16384 (8 MiB)
put(0x1C, u32(rb))           # read_hook
put(0x20, u32(fail))         # read_block_hook（先给个失败桩）
put(0x24, u32(fail))         # write_hook
put(0x28, u32(fail))         # write_block_hook
put(0x2C, u32(fail))         # erase_hook
name = b'nand_firmware\x00'
put(0x30, name + b'\x00' * (16 - len(name)))

open('/tmp/bdev_struct.bin', 'wb').write(buf)
open('/tmp/bdev_listhead.bin', 'wb').write(u32(0x9FF3D200))   # 链表头 -> 我们的设备
open('/tmp/bdev_stub.bin', 'wb').write(stub)

# 假 syscfg：偏移 0x4000 处，首字 0x53436667，后面给 version/entries
nand = bytearray(0x8000)
syscfg_off = 0x4000
struct.pack_into('<I', nand, syscfg_off, 0x53436667)   # magic
struct.pack_into('<I', nand, syscfg_off + 4, 0x00010000)  # version
struct.pack_into('<I', nand, syscfg_off + 8, 1)           # entries
open('/tmp/fake_nand.bin', 'wb').write(nand)
print('struct 0x50 bytes, listhead -> 0x9FF3D200, fake nand 0x8000 bytes')
PY
