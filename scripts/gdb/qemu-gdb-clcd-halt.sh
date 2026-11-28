#!/usr/bin/env bash
# 抓 0x9ff09ba4 自旋处的寄存器与字符串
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
  -display none -monitor none -serial none -S -gdb tcp::12395 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/h2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12395
hbreak *0x9ff09ba4
continue
printf "SPIN r0=%08x r1=%08x r2=%08x r3=%08x r4=%08x r5=%08x r6=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$r4,$r5,$r6,$lr
printf "  r4 -> "; x/s $r4
printf "  r5 -> "; x/s $r5
printf "  栈顶:\n"; x/6wx $sp
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/h2.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
