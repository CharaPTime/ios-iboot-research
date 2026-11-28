#!/usr/bin/env bash
# 抓"谁把 0x9ff39e20 清零"的现场
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobsszero.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/nand_struct.bin,addr=0x9FF39E20,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12382 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/wp2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12382
watch *(unsigned int*)0x9ff39e20
continue
printf "WP pc=%08x lr=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$r0,$r1,$r2,$r3
x/6i $lr-12
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/wp2.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
