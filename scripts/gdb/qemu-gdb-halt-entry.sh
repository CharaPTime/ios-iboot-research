#!/bin/bash
# 断在 halt 函数入口 0xbff21b08，读 LR 找到调用者
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12373 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/hf.gdb <<'EOF'
set pagination off
set confirm off
target remote :12373
hbreak *0xbff21b08
continue
printf "HALT-ENTRY pc=%08x lr=%08x sp=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$sp,$r0,$r1,$r2,$r3
printf "调用者附近:\n"
x/10i $lr-20
printf "栈顶 6 字:\n"
x/6wx $sp
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/hf.gdb 2>&1 | tail -18
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
