#!/bin/bash
# 搬迁完成后（断在 0xbff00040），对比源与目标在 0x2067c 处的内容，并读搬迁长度
set -e
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file="$ART/iBoot_p101_p4.bin",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12365 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/reloc2.gdb <<'EOF'
set pagination off
set confirm off
target remote :12365
hbreak *0xbff00040
continue
printf "=== 搬迁后现场 ===\n"
printf "0x9ff00314 (长度字) = "
x/1wx 0x9ff00314
printf "\n源 0x9ff20670..0x9ff206a0:\n"
x/12wx 0x9ff20670
printf "\n目标 0xbff20670..0xbff206a0:\n"
x/12wx 0xbff20670
printf "\n目标 0xbff00000..0xbff00010:\n"
x/4wx 0xbff00000
kill
quit
EOF
timeout 150 gdb-multiarch -q -batch -x /tmp/reloc2.gdb 2>&1 | tail -20
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
