#!/bin/bash
# 异常向量在 VBAR=0：0x4 = 未定义指令。断在 0x4，看 LR_und（出错地址）
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$HOME/ipsw/ipad4/iBoot.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12362 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/z4.gdb <<'EOF'
set pagination off
set confirm off
target remote :12362
hbreak *0x4
continue
printf "VEC4 pc=%08x lr=%08x cpsr=%08x sp=%08x\n", $pc,$lr,$cpsr,$sp
printf "  lr-8 附近:\n"
x/8i $lr-8
printf "  r0=%08x r1=%08x r2=%08x r3=%08x r12=%08x\n", $r0,$r1,$r2,$r3,$r12
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/z4.gdb 2>&1 | tail -18
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
