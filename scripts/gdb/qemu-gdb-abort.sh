#!/bin/bash
# 断在数据异常向量（搬迁后 VBAR 应该是 0xbff00000，data abort @ +0x10）
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12368 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/abt.gdb <<'EOF'
set pagination off
set confirm off
target remote :12368
hbreak *0xbff00010
hbreak *0x9ff00010
continue
printf "ABT pc=%08x lr=%08x cpsr=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$cpsr,$r0,$r1,$r2,$r3
x/8i $lr-16
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/abt.gdb 2>&1 | tail -16
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
