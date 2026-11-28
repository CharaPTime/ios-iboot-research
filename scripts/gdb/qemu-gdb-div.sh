#!/bin/bash
# 在 __udivdi3 入口断下：r0:r1 = 被除数，r2:r3 = 除数；看谁为 0、谁调用的
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12353 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/div.gdb <<'EOF'
set pagination off
set confirm off
target remote :12353
break *0x9ff2a4c8
continue
printf "DIV r0=%08x r1=%08x r2=%08x r3=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$lr
printf "   被除数=0x%08x%08x  除数=0x%08x%08x\n", $r1,$r0,$r3,$r2
x/6i $lr-10
kill
quit
EOF
timeout 90 gdb-multiarch -q -batch -x /tmp/div.gdb 2>&1 | grep -E 'DIV|被除数|0x9ff|=>' | head -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
