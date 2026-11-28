#!/bin/bash
# 用打了 IMPDEF 补丁的镜像再抓一次异常现场
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12363 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/z5.gdb <<'EOF'
set pagination off
set confirm off
target remote :12363
hbreak *0x4
hbreak *0x8
hbreak *0xc
continue
printf "VEC pc=%08x lr=%08x cpsr=%08x\n", $pc,$lr,$cpsr
x/6i $lr-8
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/z5.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
