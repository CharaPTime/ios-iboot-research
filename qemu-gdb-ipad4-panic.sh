#!/bin/bash
# iBoot 现在停在 0xbff21b1a 的自旋（panic）。抓现场里的字符串指针。
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12367 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/ph.gdb <<'EOF'
set pagination off
set confirm off
target remote :12367
hbreak *0xbff21b1a
continue
printf "HALT r0=%08x r1=%08x r4=%08x r5=%08x r6=%08x lr=%08x sp=%08x\n", $r0,$r1,$r4,$r5,$r6,$lr,$sp
x/10wx $sp
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/ph.gdb 2>&1 | grep -E '^HALT|0xbff' | head -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
