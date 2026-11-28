#!/usr/bin/env bash
# 断在 iPad 4 的 panic/reboot 函数入口（0xbff21b08），拿调用者
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_rsa_debug_cp15.bin",addr=0x9FF00000,force-raw=on \
  -display none -monitor none -serial none -S -gdb tcp::12412 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/p4.gdb <<'EOF'
set pagination off
set confirm off
target remote :12412
hbreak *0xbff21b08
continue
printf "PANIC 入口: r0=%08x lr=%08x sp=%08x\n", $r0, $lr, $sp
printf "  调用者附近:\n"
x/8i $lr-16
printf "  栈顶 8 字:\n"
x/8wx $sp
kill
quit
EOF
timeout 300 gdb-multiarch -q -batch -x /tmp/p4.gdb 2>&1 | tail -18
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
