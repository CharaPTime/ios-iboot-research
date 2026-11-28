#!/usr/bin/env bash
# 断在 task_yield（0xdc68）与 tasks_setup（0xdab8），看调度器是否初始化
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial none -S -gdb tcp::12404 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/ty2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12404
hbreak *0xdab8
hbreak *0xdc68
continue
printf "命中 pc=%08x  r0=%08x lr=%08x\n", $pc, $r0, $lr
printf "CurrentRunning(0x43070) = %08x\n", *(unsigned int*)0x43070
printf "IRQTask(0x49dd8) = %08x\n", *(unsigned int*)0x49dd8
printf "bootstrapTask 前 8 字:\n"
x/8wx 0x49ca4
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/ty2.gdb 2>&1 | tail -12
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
