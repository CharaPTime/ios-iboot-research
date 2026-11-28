#!/bin/bash
# 在 epoch 比较指令处断下，看 iBoot 算出来的 epoch 和它读到的 SCRATCH0
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IBOOT=/mnt/e/iOS/qemu-a5/iBoot_patched.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IBOOT",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12347 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/epoch.gdb <<'EOF'
set pagination off
set confirm off
target remote :12347
break *0x9ff17584
continue
printf "EPOCH r0=%08x  SCRATCH0(r4)=%08x  (r4>>24=%02x)\n", $r0, $r4, ($r4 >> 24)
kill
quit
EOF
timeout 60 gdb-multiarch -q -batch -x /tmp/epoch.gdb 2>&1 | grep -E '^EPOCH'
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
