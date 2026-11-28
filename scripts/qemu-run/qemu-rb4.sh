#!/usr/bin/env bash
# cave 已在安全位置；现在换回"真的拷贝数据"的 read_hook，看 iBoot 能否读到 syscfg
set -e
cd /mnt/e/iOS/iboot-build

# 拷贝型 read_hook
cat > /tmp/rb4.s <<'EOF'
    .syntax unified
    .thumb
    .text
    .global _rb
    .thumb_func
_rb:
    push    {r4, r5, r6, r7, lr}
    ldr     r6, [sp, #20]
    ldr     r4, =0x81000000
    adds    r4, r4, r2
    movs    r5, #0
1:
    cmp     r5, r6
    bge     2f
    ldrb    r7, [r4, r5]
    strb    r7, [r1, r5]
    adds    r5, r5, #1
    b       1b
2:
    movs    r0, r6
    pop     {r4, r5, r6, r7, pc}
    .pool
EOF
arm-none-eabi-as -mthumb -o /tmp/rb4.o /tmp/rb4.s
arm-none-eabi-objcopy -O binary -j .text /tmp/rb4.o /tmp/rb4.bin
echo "rb4: $(stat -c%s /tmp/rb4.bin) bytes"

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev3.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk3.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/rb4-serial.txt" \
  -d int,in_asm -D "$ART/rb4.log" 2> "$ART/rb4-err.txt" || true

echo "串口: $(stat -c%s "$ART/rb4-serial.txt") bytes"
echo "Undefined Instruction: $(grep -c 'Undefined Instruction' "$ART/rb4.log" || echo 0)"
echo "IRQ: $(grep -c 'Taking exception 5' "$ART/rb4.log" || echo 0)"
echo "== 是否执行到桩 =="
grep -c '0x812002' "$ART/rb4.log" || echo 0
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/rb4.log" | tail -10
