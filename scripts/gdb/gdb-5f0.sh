#!/usr/bin/env bash
# 断在 0x5f0（缓存函数中段），看是怎么到这里的
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad1 -m 256 \
  -device loader,file="$ART/ipad_1g_openiboot.bin",addr=0x0,force-raw=on \
  -display none -monitor none -serial none -S -gdb tcp::12402 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/c5.gdb <<'EOF'
set pagination off
set confirm off
target remote :12402
hbreak *0x5f0
continue
printf "抵达 0x5f0: r0=%08x r1=%08x r2=%08x r3=%08x lr=%08x sp=%08x\n", $r0,$r1,$r2,$r3,$lr,$sp
printf "  栈顶 8 字:\n"
x/8wx $sp
printf "  LR 附近:\n"
x/4i $lr-8
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/c5.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
