#!/bin/bash
# 在 panic 格式化调用处断下，dump 栈找 _LookupFTL 的返回地址
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12375 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/st.gdb <<'EOF'
set pagination off
set confirm off
target remote :12375
hbreak *0xbff22052
continue
printf "SP=%08x LR=%08x\n", $sp, $lr
x/48wx $sp
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/st.gdb 2>&1 | tail -16
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
