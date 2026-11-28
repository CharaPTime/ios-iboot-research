#!/usr/bin/env bash
# 跑：跳过 .bss 清零 + 预载 blockdev 链表头/结构/桩 + 假 NAND（含 syscfg）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"

timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobsszero.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_listhead.bin,addr=0x9FF3C000,force-raw=on \
  -device loader,file=/tmp/bdev_struct.bin,addr=0x9FF3D200,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3D300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fk-serial.txt" \
  -d unimp,in_asm -D "$ART/fk.log" 2> "$ART/fk-err.txt" || true

echo "串口: $(stat -c%s "$ART/fk-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/fk-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fk.log")"
echo "翻译块: $(grep -c '^IN:' "$ART/fk.log")"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fk.log" | tail -10
echo "== 是否有 SysCfg 相关活动（hook 是否被调用）=="
grep -c '8100\|8104' "$ART/fk.log" || true
