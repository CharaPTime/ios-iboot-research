#!/bin/bash
# 看设备扫描循环里 r6（表基址）与表项内容，判断它在找什么
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12359 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/scan.gdb <<'EOF'
set pagination off
set confirm off
target remote :12359
break *0x9ff10316
continue
printf "SCAN r6(table)=%08x r4=%08x r3=%08x r0=%08x\n", $r6,$r4,$r3,$r0
printf "  表项 0x%08x 前后:\n", $r3
x/8wx $r3
printf "  被扫描的表头（r6 前 16 字）:\n"
x/16wx $r6
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/scan.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
