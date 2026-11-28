#!/bin/bash
# 断在 NAND 命令执行处，看 r5 指向哪个全局结构、[r5+16] 是不是 NULL
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12360 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/ctx.gdb <<'EOF'
set pagination off
set confirm off
target remote :12360
break *0x9ff102ca
continue
printf "CTX r5=%08x r2=[r5+16]=%08x r0=%08x r1=%08x lr=%08x\n", $r5, *(unsigned int*)($r5+16), $r0, $r1, $lr
printf "  结构体 [r5] 起 20 字:\n"
x/20wx $r5
printf "  调用者:\n"
x/6i $lr-10
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/ctx.gdb 2>&1 | tail -22
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
