#!/bin/bash
# panic 时看 PMGR 的 SCRATCH0/SCRATCH13 到底是什么值
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12358 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/scr.gdb <<'EOF'
set pagination off
set confirm off
target remote :12358
break *0x9ff180cc
continue
printf "SCRATCH0  = "
x/1wx 0x3f106000
printf "SCRATCH13 = "
x/1wx 0x3f106034
printf "SCRATCH1  = "
x/1wx 0x3f106004
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/scr.gdb 2>&1 | tail -8
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
