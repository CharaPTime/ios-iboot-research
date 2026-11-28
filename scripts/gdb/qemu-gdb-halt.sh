#!/bin/bash
# 用 gdb 连 QEMU，在 halt 函数入口下断点，看是谁调用的（LR）以及寄存器状态
set -e
command -v gdb-multiarch >/dev/null 2>&1 || sudo apt-get install -y gdb-multiarch > /tmp/apt-gdb.log 2>&1
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
IBOOT=/mnt/e/iOS/qemu-a5/iBoot_patched.bin

./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IBOOT",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -S -gdb tcp::12345 > /dev/null 2>&1 &
QPID=$!
sleep 2

cat > /tmp/halt.gdb <<'EOF'
set pagination off
set confirm off
target remote :12345
break *0x9ff17c78
continue
printf "\n=== 到达 halt 函数 ===\n"
info registers r0 r1 r2 r3 r4 r5 r6 r7 lr sp pc
printf "\n=== 栈回溯（手工：读栈上的 LR 链）===\n"
x/8wx $sp
printf "\n=== 调用者附近的码（LR-8 开始）===\n"
x/6i $lr-8
kill
quit
EOF
timeout 60 gdb-multiarch -q -batch -x /tmp/halt.gdb 2>&1 | tail -40
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
