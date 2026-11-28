#!/usr/bin/env bash
# 用 QEMU 内置的 -d int 直接看异常（向量号 + 出错地址）
set -e
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_fakebdev2.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/bdev_struct3.bin,addr=0x9FF3E100,force-raw=on \
  -device loader,file=/tmp/bdev_stub.bin,addr=0x9FF3E200,force-raw=on \
  -device loader,file=/tmp/lk_cave.bin,addr=0x9FF3E300,force-raw=on \
  -device loader,file=/tmp/fake_nand.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d int -D "$ART/int.log" 2>/dev/null || true

echo "== 异常记录 =="
grep -iE 'taking exception|exception' "$ART/int.log" | head -10
echo
echo "== 前 20 条异常 =="
grep -n 'Taking exception' "$ART/int.log" | head -5
echo
echo "== 最后 20 行 =="
tail -20 "$ART/int.log"
