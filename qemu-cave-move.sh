#!/usr/bin/env bash
# 把 cave 挪到远离栈/堆/镜像的地方：0x81200000 起（DRAM 内，靠前且未被使用）
set -e
cd /mnt/e/iOS/iboot-build

TRAMP=0x81200000
RB=0x81200200
STRUCT=0x81201000

python3 - "$TRAMP" "$RB" "$STRUCT" <<'PY'
import struct, sys
tramp, rb, struct_addr = int(sys.argv[1],16), int(sys.argv[2],16), int(sys.argv[3],16)

def u32(v): return struct.pack('<I', v)

# 结构体
buf = bytearray(0x100)
def put(off, d): buf[off:off+len(d)] = d
put(0x00, u32(0))
put(0x08, u32(0x200))
put(0x0C, u32(0x4000))
put(0x10, u32(9))
put(0x1C, u32(rb))
for off in range(0x04, 0x100, 4):
    if off in (0x08,0x0C,0x10,0x1C) or 0x30 <= off < 0x40:
        continue
    put(off, u32(0))
name = b'nand_firmware\x00'
put(0x30, name + b'\x00'*(16-len(name)))
open('/tmp/bdev_safe2.bin','wb').write(buf)

# patch lookup：ldr r0,=TRAMP ; bx r0 ; .word TRAMP
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobss_wait2.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_fakebdev3.bin'
d = bytearray(open(src,'rb').read())
off = 0x1b964
d[off:off+8] = struct.pack('<HHI', 0x4800, 0x4700, tramp)
open(dst,'wb').write(d)
print('tramp=%#x rb=%#x struct=%#x' % (tramp, rb, struct_addr))
print('wrote', dst)
PY

# trampoline 里返回的结构地址也要改：重新汇编
cat > /tmp/lk3.s <<EOF
    .syntax unified
    .thumb
    .text
    .global _lk
    .thumb_func
_lk:
    push    {r4, lr}
    ldr     r1, =0x9FF2BC8C
    mov     r2, r0
1:
    ldrb    r3, [r1]
    ldrb    r4, [r2]
    cmp     r3, r4
    bne     2f
    cmp     r3, #0
    beq     3f
    adds    r1, r1, #1
    adds    r2, r2, #1
    b       1b
3:
    ldr     r0, =$STRUCT
    pop     {r4, pc}
2:
    movs    r0, #0
    pop     {r4, pc}
    .pool
EOF
printf '    .syntax unified\n    .thumb\n    .text\n    .global _rb\n    .thumb_func\n_rb:\n    ldr r0, [sp]\n    bx lr\n    .pool\n' > /tmp/rb3.s

python3 -c "print(hex($STRUCT))"
sed -i "s/0x9FF3E100/0x81201000/" /tmp/lk3.s || true
arm-none-eabi-as -mthumb -o /tmp/lk3.o /tmp/lk3.s
arm-none-eabi-objcopy -O binary -j .text /tmp/lk3.o /tmp/lk3.bin
arm-none-eabi-as -mthumb -o /tmp/rb3.o /tmp/rb3.s
arm-none-eabi-objcopy -O binary -j .text /tmp/rb3.o /tmp/rb3.bin
echo "tramp=$(stat -c%s /tmp/lk3.bin) bytes, rb=$(stat -c%s /tmp/rb3.bin) bytes"

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev3.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb3.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk3.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/cv-serial.txt" \
  -d int,in_asm -D "$ART/cv.log" 2> "$ART/cv-err.txt" || true

echo "串口: $(stat -c%s "$ART/cv-serial.txt") bytes"
echo "Undefined Instruction: $(grep -c 'Undefined Instruction' "$ART/cv.log" || echo 0)"
echo "IRQ: $(grep -c 'Taking exception 5' "$ART/cv.log" || echo 0)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/cv.log" | tail -8
