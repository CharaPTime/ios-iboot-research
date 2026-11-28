#!/usr/bin/env bash
# 对比实验：未知字段分别填 0 / 数据缓冲指针，看哪种能走得更远
set -e
cd /mnt/e/iOS/iboot-build

python3 - <<'PY'
import struct
def u32(v): return struct.pack('<I', v)

def build(unknown_value, path, name="nand_firmware"):
    buf = bytearray(0x100)
    def put(off, d): buf[off:off+len(d)] = d
    put(0x00, u32(0))
    put(0x08, u32(0x200))
    put(0x0C, u32(0x4000))
    put(0x10, u32(9))
    put(0x1C, u32(0x9FF3E200))      # read_hook -> safe 桩
    for off in range(0x04, 0x100, 4):
        if off in (0x08,0x0C,0x10,0x1C) or 0x30 <= off < 0x40:
            continue
        put(off, u32(unknown_value))
    n = name.encode() + b'\x00'
    put(0x30, n + b'\x00'*(16-len(n)))
    open(path,'wb').write(buf)

build(0, '/tmp/bdev_zero.bin')                 # 未知字段 = 0
build(0x9FF3F000, '/tmp/bdev_data.bin')        # 未知字段 = 指向全 0 数据缓冲
print('built /tmp/bdev_zero.bin and /tmp/bdev_data.bin')
PY

ART=/mnt/e/iOS/iboot-build/artifacts
DATA=https://placeholder
python3 -c "open('/tmp/zerobuf.bin','wb').write(bytes(0x100))"

for tag in zero data; do
  echo "########## 未知字段 = $tag"
  cd "$HOME/qemu-8.2.0/build"
  timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
    -device loader,file="$ART/iBoot_fakebdev2.bin",addr=0x9FF00000,force-raw=on \
    -device loader,file=/tmp/bdev_$tag.bin,addr=0x9FF3E100,force-raw=on \
    -device loader,file=/tmp/safe_cave.bin,addr=0x9FF3E200,force-raw=on \
    -device loader,file=/tmp/lk_cave.bin,addr=0x9FF3E300,force-raw=on \
    -device loader,file=/tmp/zerobuf.bin,addr=0x9FF3F000,force-raw=on \
    -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -display none -monitor none -serial none \
    -d int -D "$ART/fld-$tag.log" 2>/dev/null || true
  echo "  Undefined Instruction: $(grep -c 'Undefined Instruction' "$ART/fld-$tag.log" || echo 0)"
  echo "  IRQ: $(grep -c 'Taking exception 5' "$ART/fld-$tag.log" || echo 0)"
done
