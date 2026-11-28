#!/usr/bin/env bash
# 断在异常处理保存完寄存器之后，读栈上保存的 LR（= 真正出错的指令地址 + 4）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct3.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/lk_cave.bin,addr=0x9FF3E300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12393 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/ab2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12393
hbreak *0x9ff19850
continue
printf "SP=%08x  SPSR=[sp]=%08x\n", $sp, *(unsigned int*)$sp
set $faultlr = *(unsigned int*)($sp + 56)
printf "saved LR = %08x  (出错指令应在 %08x 附近)\n", $faultlr, $faultlr-4
x/10i $faultlr-16
printf "保存的 r0..r3: "
x/4wx $sp+4
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/ab2.gdb 2>&1 | tail -18
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
