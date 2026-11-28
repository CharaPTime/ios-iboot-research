#!/bin/bash
# 断在 halt 函数的 bl 指令处，看是谁调用了它
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12372 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/hc.gdb <<'EOF'
set pagination off
set confirm off
target remote :12372
hbreak *0xbff21b17
continue
printf "HALT-FN pc=%08x lr=%08x sp=%08x r0=%08x r4=%08x r5=%08x r6=%08x\n", $pc,$lr,$sp,$r0,$r4,$r5,$r6
printf "调用者:\n"
x/10i $lr-20
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/hc.gdb 2>&1 | tail -16
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
