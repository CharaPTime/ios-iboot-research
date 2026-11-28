#!/usr/bin/env bash
# 抓 0x00000d14 处的函数指针表读取
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial none -S -gdb tcp::12401 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/fb.gdb <<'EOF'
set pagination off
set confirm off
target remote :12401
hbreak *0xd1a
continue
printf "r0=%08x  r0+0x12e4=%08x  [r0+0x12e4]=%08x\n", $r0, $r0+0x12e4, *(unsigned int*)($r0+0x12e4)
printf "r4=%08x r5=%08x sp=%08x lr=%08x\n", $r4,$r5,$sp,$lr
printf "附近内存:\n"
x/8wx $r0+0x12c0
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/fb.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
