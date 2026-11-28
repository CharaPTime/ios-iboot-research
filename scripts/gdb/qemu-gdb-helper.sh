#!/bin/bash
# 断在除法辅助 0x9ff2a598 入口，看它拿到的被除数/除数（r0:r1 / r2:r3）
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12355 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/divh.gdb <<'EOF'
set pagination off
set confirm off
target remote :12355
break *0x9ff2a598 if $r2 == 0 && $r3 == 0
continue
printf "HELPER r0=%08x r1=%08x r2=%08x r3=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$lr
x/6i $lr-10
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/divh.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
