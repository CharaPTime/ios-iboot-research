#!/usr/bin/env bash
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobsszero.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/nand_struct.bin,addr=0x9FF39E20,force-raw=on \
  -device loader,file=/tmp/nand_cave.bin,addr=0x9FF3D000,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12381 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/scan2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12381
hbreak *0x9ff10316
continue
printf "SCAN r6=%08x r3=%08x r4=%08x r0=%08x r1=%08x\n", $r6,$r3,$r4,$r0,$r1
printf "  表头 0x9ff39e20:\n"
x/24wx 0x9ff39e20
printf "  cave 0x9ff3d000:\n"
x/8wx 0x9ff3d000
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/scan2.gdb 2>&1 | tail -18
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
