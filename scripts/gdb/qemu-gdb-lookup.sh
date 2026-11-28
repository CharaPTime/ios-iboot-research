#!/usr/bin/env bash
# 断在 lookup_blockdev，看它查的名字是什么、链表头是否还是我们的指针
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobss_wait2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_listhead.bin,addr=0x9FF3C000,force-raw=on \
  -device loader,file=/tmp/bdev_struct.bin,addr=0x9FF3D200,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3D300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12390 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/lk.gdb <<'EOF'
set pagination off
set confirm off
target remote :12390
hbreak *0x9ff1b964
continue
printf "LOOKUP r0(name)=%08x -> ", $r0
x/s $r0
printf "list head [0x9ff3c000] = "
x/1wx 0x9ff3c000
printf "our struct @0x9ff3d200:\n"
x/20wx 0x9ff3d200
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/lk.gdb 2>&1 | tail -30
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
