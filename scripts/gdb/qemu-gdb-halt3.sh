#!/bin/bash
# 节拍中断后立刻 halt：再用 gdb 抓一次 panic 现场，看这次是什么错
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
IMG="$ART/iBoot_dtskip.bin"

./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12348 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/halt3.gdb <<'EOF'
set pagination off
set confirm off
target remote :12348
break *0x9ff17c78
continue
printf "HALT r0=%08x r4=%08x r5=%08x r6=%08x lr=%08x\n", $r0, $r4, $r5, $r6, $lr
kill
quit
EOF
timeout 90 gdb-multiarch -q -batch -x /tmp/halt3.gdb 2>&1 | grep -E '^HALT'
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
