#!/usr/bin/env bash
# 断在关机例程入口，看谁调用了它
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12396 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/pw.gdb <<'EOF'
set pagination off
set confirm off
target remote :12396
hbreak *0x9ff09b0c
continue
printf "POWEROFF 被调用: r0=%08x lr=%08x sp=%08x\n", $r0, $lr, $sp
printf "  调用者:\n"
x/10i $lr-20
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/pw.gdb 2>&1 | tail -16
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
