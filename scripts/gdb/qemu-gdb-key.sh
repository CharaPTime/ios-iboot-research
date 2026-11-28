#!/usr/bin/env bash
# 断在 syscfg 条目搜索函数，读它要找的 key（r0）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nosig.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk4.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/nand_a.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12398 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/key.gdb <<'EOF'
set pagination off
set confirm off
target remote :12398
hbreak *0x9ff167b8
continue
printf "SEARCH key r0 = 0x%08x  (", $r0
printf "%c", ($r0 & 0xff)
printf "%c", (($r0 >> 8) & 0xff)
printf "%c", (($r0 >> 16) & 0xff)
printf "%c)\n", (($r0 >> 24) & 0xff)
printf "  r1=%08x r2=%08x lr=%08x\n", $r1, $r2, $lr
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/key.gdb 2>&1 | tail -10
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
