#!/bin/bash
# 在搬迁后的 halt 函数处断下（iPad 2 是 0x9ff17c78，这里试 0xbff17c78），读原因字符串
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12370 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/h4p.gdb <<'EOF'
set pagination off
set confirm off
target remote :12370
hbreak *0xbff17c78
hbreak *0xbff1ef00
continue
printf "HIT pc=%08x r0=%08x r1=%08x r4=%08x r5=%08x r6=%08x lr=%08x\n", $pc,$r0,$r1,$r4,$r5,$r6,$lr
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/h4p.gdb 2>&1 | tail -10
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
