#!/usr/bin/env bash
# 抓 iPad 4 halt 处的调用链
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot4_rsa_debug_cp15.bin",addr=0x9FF00000,force-raw=on \
  -display none -monitor none -serial none -S -gdb tcp::12410 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/i4.gdb <<'EOF'
set pagination off
set confirm off
target remote :12410
hbreak *0xbff21b1a
continue
printf "HALT pc=%08x lr=%08x sp=%08x r0=%08x r1=%08x r2=%08x r3=%08x\n", $pc,$lr,$sp,$r0,$r1,$r2,$r3
printf "栈上 24 个字（找返回地址）:\n"
x/24wx $sp
kill
quit
EOF
timeout 240 gdb-multiarch -q -batch -x /tmp/i4.gdb 2>&1 | tail -22
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
