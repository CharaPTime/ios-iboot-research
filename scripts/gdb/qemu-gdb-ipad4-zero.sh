#!/bin/bash
# iPad 4 iBoot 跑到地址 0 去了：抓住那一刻，看 LR/CPSR，判断是异常还是跳转到空指针
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$HOME/ipsw/ipad4/iBoot.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12361 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/z.gdb <<'EOF'
set pagination off
set confirm off
target remote :12361
break *0x0
continue
printf "AT0 pc=%08x lr=%08x cpsr=%08x sp=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$cpsr,$sp,$r0,$r1,$r2,$r3
x/6i $lr-8
kill
quit
EOF
timeout 90 gdb-multiarch -q -batch -x /tmp/z.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
