#!/bin/bash
# 再抓一次 halt 时的寄存器，看看现在的 panic 字符串是什么
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IBOOT=/mnt/e/iOS/qemu-a5/iBoot_patched.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IBOOT",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12346 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/halt2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12346
break *0x9ff17c78
continue
printf "REGS r0=%08x r1=%08x r2=%08x r3=%08x r4=%08x r5=%08x r6=%08x lr=%08x\n", $r0, $r1, $r2, $r3, $r4, $r5, $r6, $lr
kill
quit
EOF
timeout 60 gdb-multiarch -q -batch -x /tmp/halt2.gdb 2>&1 | grep -E '^REGS'
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
