#!/bin/bash
# 在 __udivdi3（0xbff34410）入口等"除数为 0"的那次调用，抓 LR = _LookupFTL 的调用点
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12376 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/dz.gdb <<'EOF'
set pagination off
set confirm off
target remote :12376
hbreak *0xbff34410 if $r2 == 0 && $r3 == 0
continue
printf "DIV0 pc=%08x lr=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$r0,$r1,$r2,$r3
printf "调用者附近:\n"
x/12i $lr-20
kill
quit
EOF
timeout 240 gdb-multiarch -q -batch -x /tmp/dz.gdb 2>&1 | tail -18
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
