#!/bin/bash
# A：在 NULL 轮询处断下来，看这个指针是谁给它的
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin

./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12350 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/nulltrace.gdb <<'EOF'
set pagination off
set confirm off
target remote :12350
break *0x9ff0929a
continue
printf "\n=== 命中 NULL 轮询 ===\n"
printf "r0=%08x r1=%08x r2=%08x r3=%08x r4=%08x r5=%08x r6=%08x r7=%08x\n", $r0,$r1,$r2,$r3,$r4,$r5,$r6,$r7
printf "sp=%08x lr=%08x pc=%08x\n", $sp, $lr, $pc
printf "\n=== 栈顶 16 字 ===\n"
x/16wx $sp
printf "\n=== 调用者附近（lr-16）===\n"
x/10i $lr-16
kill
quit
EOF
timeout 90 gdb-multiarch -q -batch -x /tmp/nulltrace.gdb 2>&1 | tail -35
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
