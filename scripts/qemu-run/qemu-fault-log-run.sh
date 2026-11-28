#!/usr/bin/env bash
# 用之前加在 arm_deliver_fault 里的 A5DBG_FAULT 日志，直接看数据异常的出错 PC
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
  -d unimp,guest_errors -D "$ART/fault.log" 2> "$ART/fault-err.txt" || true

echo "== A5DBG_FAULT 日志 =="
grep 'A5DBG_FAULT' "$ART/fault-err.txt" | head -20
echo "计数: $(grep -c 'A5DBG_FAULT' "$ART/fault-err.txt" || echo 0)"
echo
echo "== 其它异常相关 =="
grep -iE 'abort|fault|unsupported' "$ART/fault-err.txt" | head -10
