#!/usr/bin/env bash
# 在 4 个关机调用点下断点，看实际命中哪一个
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12397 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/four.gdb <<'EOF'
set pagination off
set confirm off
target remote :12397
hbreak *0x9ff00c4e
hbreak *0x9ff00f86
hbreak *0x9ff01004
hbreak *0x9ff0a924
continue
printf "命中 pc=%08x r0=%08x r1=%08x r2=%08x r3=%08x lr=%08x\n", $pc,$r0,$r1,$r2,$r3,$lr
printf "  前文:\n"
x/8i $pc-16
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/four.gdb 2>&1 | tail -16
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
