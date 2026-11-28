#!/bin/bash
# 用写监视点抓"关时钟/掉电"那条写的发起者（0x3f103020 是 PMGR 的 quiesce 寄存器之一）
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12371 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/wp.gdb <<'EOF'
set pagination off
set confirm off
target remote :12371
watch *(unsigned int*)0x3f103020
continue
printf "WP pc=%08x lr=%08x r0=%08x r1=%08x r2=%08x\n", $pc,$lr,$r0,$r1,$r2
x/6i $lr-12
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/wp.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
