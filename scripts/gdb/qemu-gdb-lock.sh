#!/bin/bash
# iBoot 现在卡在 0x9ff17732-0x9ff17742 的"比较 4 bit 字段"循环里：
# 看它读的是哪个地址、期望值是多少、实际读到多少。
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12357 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/lock.gdb <<'EOF'
set pagination off
set confirm off
target remote :12357
break *0x9ff17740
continue
printf "LOCK ip=%08x r2(expect)=%08x r3(actual)=%08x r4=%08x r5=%08x lr=%08x\n", $ip,$r2,$r3,$r4,$r5,$lr
x/1wx $ip
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/lock.gdb 2>&1 | tail -8
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
