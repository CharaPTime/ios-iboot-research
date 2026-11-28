#!/usr/bin/env bash
# 抓数据异常现场（向量 0x10），看是谁解引用了什么
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct2.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12391 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/ab.gdb <<'EOF'
set pagination off
set confirm off
target remote :12391
hbreak *0x10
continue
printf "ABORT pc=%08x lr=%08x cpsr=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$cpsr,$r0,$r1,$r2,$r3
x/8i $lr-16
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/ab.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
