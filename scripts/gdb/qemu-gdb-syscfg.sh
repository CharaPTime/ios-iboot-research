#!/usr/bin/env bash
# 断在 syscfg 校验函数 FUN_9ff16844，看它是否被调用、参数是什么
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev3.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/lk3.bin,addr=0x81200000,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12394 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/sc.gdb <<'EOF'
set pagination off
set confirm off
target remote :12394
hbreak *0x9ff16844
continue
printf "SYSCFG-FN 被调用! r0=%08x r1=%08x r2=%08x r3=%08x lr=%08x\n", $r0,$r1,$r2,$r3,$lr
printf "  调用者:\n"
x/6i $lr-12
kill
quit
EOF
timeout 200 gdb-multiarch -q -batch -x /tmp/sc.gdb 2>&1 | tail -14
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
