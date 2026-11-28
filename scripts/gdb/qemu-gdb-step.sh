#!/bin/bash
# 单步走过 0x9ff2067c 附近，找到真正触发异常的那一条
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12366 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/step.gdb <<'EOF'
set pagination off
set confirm off
target remote :12366
hbreak *0x9ff20678
continue
printf "START pc=%08x cpsr=%08x\n", $pc, $cpsr
si
printf "1 pc=%08x cpsr=%08x\n", $pc, $cpsr
si
printf "2 pc=%08x cpsr=%08x\n", $pc, $cpsr
si
printf "3 pc=%08x cpsr=%08x\n", $pc, $cpsr
si
printf "4 pc=%08x cpsr=%08x\n", $pc, $cpsr
si
printf "5 pc=%08x cpsr=%08x\n", $pc, $cpsr
si
printf "6 pc=%08x cpsr=%08x\n", $pc, $cpsr
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/step.gdb 2>&1 | grep -E '^(START|[0-9] pc)'
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
