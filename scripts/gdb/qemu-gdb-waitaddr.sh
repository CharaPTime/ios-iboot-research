#!/usr/bin/env bash
# 抓等待循环里 r3 的值（= ctx + 0x4c 的地址）
set -e
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12399 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/w.gdb <<'EOF'
set pagination off
set confirm off
target remote :12399
hbreak *0x9ff10316
continue
printf "WAIT r3=%08x (=ctx+0x4c)  r6=%08x fp=%08x r4=%08x r0=%08x\n", $r3,$r6,$fp,$r4,$r0
printf "  [r3] = "; x/1wx $r3
printf "  ctx base [0x9ff39e20..]:\n"
x/6wx 0x9ff39e20
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/w.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
