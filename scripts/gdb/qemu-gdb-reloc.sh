#!/bin/bash
# 断在搬迁后的入口 0xBFF00040/0xBFF00000，看是谁跳过去的（LR）以及目标内存内容
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12364 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/reloc.gdb <<'EOF'
set pagination off
set confirm off
target remote :12364
hbreak *0xbff00000
hbreak *0xbff00040
continue
printf "RELOC pc=%08x lr=%08x sp=%08x r0=%08x r1=%08x r2=%08x cpsr=%08x\n", $pc,$lr,$sp,$r0,$r1,$r2,$cpsr
printf "  0xBFF00000 前 16 字:\n"
x/16wx 0xbff00000
printf "  0x9FF00000 前 4 字（原镜像）:\n"
x/4wx 0x9ff00000
printf "  LR-8 附近:\n"
x/8i $lr-8
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/reloc.gdb 2>&1 | tail -24
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
