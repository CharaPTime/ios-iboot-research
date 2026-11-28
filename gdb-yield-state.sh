#!/usr/bin/env bash
# 断在 yield（0x717），检查任务表状态
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial none -S -gdb tcp::12403 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/ty.gdb <<'EOF'
set pagination off
set confirm off
target remote :12403
hbreak *0x717
continue
printf "yield: r0=%08x sp=%08x lr=%08x\n", $r0, $sp, $lr
printf "CurrentRunning(0x43070) = %08x\n", *(unsigned int*)0x43070
printf "bootstrapTask(0x49ca4) 前 12 字:\n"
x/12wx 0x49ca4
printf "IRQTask(0x49dd8) = %08x\n", *(unsigned int*)0x49dd8
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/ty.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
