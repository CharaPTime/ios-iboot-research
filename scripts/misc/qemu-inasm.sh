#!/bin/bash
# 看 iBoot 最后执行到哪里：-d in_asm 记录每个翻译块（首次执行）
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
IBOOT=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin

timeout 5 ./qemu-system-arm \
  -M ipad2 -m 512 \
  -device loader,file="$IBOOT",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none \
  -d in_asm,guest_errors -D "$ART/iboot-inasm.log" 2> "$ART/iboot-inasm-err.txt"
echo "exit=$?"
echo "log lines: $(wc -l < "$ART/iboot-inasm.log")"
echo
echo "== 最后执行的 3 个翻译块 =="
grep -n '^IN:' "$ART/iboot-inasm.log" | tail -3
echo
tail -40 "$ART/iboot-inasm.log"
