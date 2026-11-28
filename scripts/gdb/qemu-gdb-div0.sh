#!/bin/bash
# 只在"除数为 0"的那次除法上断下来
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12354 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/div0.gdb <<'EOF'
set pagination off
set confirm off
target remote :12354
break *0x9ff2a4c8 if $r2 == 0 && $r3 == 0
continue
printf "DIV0 r0=%08x r1=%08x r2=%08x r3=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$lr
printf "   被除数=0x%08x%08x\n", $r1,$r0
x/8i $lr-14
printf "   栈:\n"
x/8wx $sp
printf "   调用者保存的 r4-r7:\n"
info registers r4 r5 r6 r7
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/div0.gdb 2>&1 | tail -25
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
