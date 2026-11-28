#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12356 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/divh2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12356
break *0x9ff2a598 if $r2 == 0 && $r3 == 0
continue
printf "HELPER r0=%08x r1=%08x r2=%08x r3=%08x r5=%08x r8=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$r5,$r8,$lr
printf "  *0x3f100038 = "
x/1wx 0x3f100038
printf "  *0x3f100000 = "
x/1wx 0x3f100000
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/divh2.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
