#!/usr/bin/env bash
# 抓第二个等待点 [r2+0x50] 的地址
set -e
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12400 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/w2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12400
hbreak *0x9ff10208
continue
printf "WAIT2 r2=%08x -> flag @ %08x  r4=%08x r8=%08x\n", $r2, $r2+0x50, $r4, $r8
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/w2.gdb 2>&1 | tail -6
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
