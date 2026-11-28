#!/usr/bin/env bash
# lookup 改成 trampoline：只对 "nand_firmware" 返回假设备，其它一律 NULL
set -e
cd /mnt/e/iOS/iboot-build

arm-none-eabi-as -mthumb -o /tmp/lk.o lookup_hook.s
arm-none-eabi-objcopy -O binary -j .text /tmp/lk.o /tmp/lk_stub.bin
echo "lookup stub: $(stat -c%s /tmp/lk_stub.bin) bytes"

python3 - <<'PY'
import struct, subprocess
stub = open('/tmp/lk_stub.bin','rb').read()
out = subprocess.run(['arm-none-eabi-objdump','-t','/tmp/lk.o'], capture_output=True, text=True).stdout
syms = {}
for line in out.splitlines():
    p = line.split()
    if len(p) >= 6 and p[-1] == '_lk':
        syms['_lk'] = int(p[0], 16)
CAVE = 0x9FF3E300
lk = CAVE + syms['_lk']
print('lk stub @%#x' % lk)

# 把 trampoline 放到 iBoot 镜像的 cave 里（0x9FF3E300 在镜像外，用预载方式加载）
open('/tmp/lk_cave.bin','wb').write(stub)

# patch lookup_blockdev 入口：ldr r0,=lk ; bx r0 ; .word lk
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobss_wait2.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_fakebdev2.bin'
d = bytearray(open(src,'rb').read())
off = 0x1b964
print('before:', d[off:off+8].hex())
d[off:off+8] = struct.pack('<HHI', 0x4800, 0x4700, lk)   # ldr r0,[pc,#0]; bx r0; .word lk
print('after :', d[off:off+8].hex())
open(dst,'wb').write(d)
print('wrote', dst)
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct3.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/lk_cave.bin,addr=0x9FF3E300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fk6-serial.txt" \
  -d unimp,in_asm -D "$ART/fk6.log" 2> "$ART/fk6-err.txt" || true

echo "串口: $(stat -c%s "$ART/fk6-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/fk6-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fk6.log")  翻译块: $(grep -c '^IN:' "$ART/fk6.log")"
echo "桩执行: $(grep -c '0x9ff3e2\|0x9ff3e3' "$ART/fk6.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fk6.log" | tail -8
