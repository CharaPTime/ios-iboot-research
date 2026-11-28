#!/bin/bash
# 第一次在 QEMU 里跑真机解密 iBoot（iOS 4.3, iBoot-1072.59）
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

IBOOT=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
ls -l "$IBOOT"

echo "== run: PC=0x9ff00040, 8s timeout =="
timeout 8 ./qemu-system-arm \
  -M ipad2 -m 512 \
  -device loader,file="$IBOOT",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -serial file:"$ART/iboot-serial.txt" \
  -monitor none -display none \
  -d unimp,guest_errors -D "$ART/iboot-unimp.log" 2> "$ART/iboot-stderr.txt"
echo "exit=$? (124 = timeout, 正常)"

echo
echo "== serial output =="
head -c 800 "$ART/iboot-serial.txt" 2>/dev/null | cat -v
echo
echo "== unimp 访问统计（按地址） =="
grep -oE '(read|write) +[0-9a-f]+' "$ART/iboot-unimp.log" 2>/dev/null | awk '{print $1, $2}' | sort | uniq -c | sort -rn | head -25
echo
echo "== 日志行数: $(wc -l < "$ART/iboot-unimp.log" 2>/dev/null) =="
echo "== stderr =="
head -20 "$ART/iboot-stderr.txt" 2>/dev/null
