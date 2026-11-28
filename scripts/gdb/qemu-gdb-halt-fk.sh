#!/usr/bin/env bash
# 抓到 halt（0x9ff17c78）时的字符串指针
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
  -display none -monitor none -serial none -S -gdb tcp::12392 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/h.gdb <<'EOF'
set pagination off
set confirm off
target remote :12392
hbreak *0x9ff17c78
continue
printf "HALT r0=%08x r1=%08x r4=%08x r5=%08x r6=%08x lr=%08x\n", $r0,$r1,$r4,$r5,$r6,$lr
x/s $r5
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/h.gdb 2>&1 | tail -8
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
