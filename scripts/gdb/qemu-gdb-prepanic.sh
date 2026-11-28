#!/bin/bash
# 断在 panic 格式化调用前（0xbff22052），看它拿到的参数（可能是函数名/原因字符串）
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12374 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/pf.gdb <<'EOF'
set pagination off
set confirm off
target remote :12374
hbreak *0xbff22052
continue
printf "PRE-PANIC r0=%08x r1=%08x r2=%08x r3=%08x r5=%08x r8=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$r5,$r8,$lr
printf "  r0 -> "; x/s $r0
printf "  r5 -> "; x/s $r5
printf "  r3 -> "; x/s $r3
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/pf.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
