#!/bin/bash
# 选项 A：跑现成的 patched iBoot（容器读取被绕过），看能不能走到显示/串口
cd "$HOME/qemu-8.2.0/build" || exit 1
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

run_one() {
  local img="$1" tag="$2"
  echo "########## $tag : $img"
  ls -l "$img"
  timeout 6 ./qemu-system-arm -M ipad2 -m 512 \
    -device loader,file="$img",addr=0x9FF00000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -serial file:"$ART/$tag-serial.txt" -display none -monitor none \
    -d unimp,guest_errors,in_asm -D "$ART/$tag.log" 2> "$ART/$tag-err.txt"
  echo "exit=$?"
  echo "  serial bytes: $(stat -c%s "$ART/$tag-serial.txt" 2>/dev/null)"
  echo "  串口内容:"; head -c 400 "$ART/$tag-serial.txt" 2>/dev/null | cat -v; echo
  echo "  MMIO 访问（前 12）:"
  grep 'a5-unimp' "$ART/$tag.log" | sed -E 's/.*(read|write) ([0-9a-f]+).*/\1 \2/' | sort | uniq -c | sort -rn | head -12
  echo "  最后执行的块:"
  grep -E '^0x[0-9a-f]+:' "$ART/$tag.log" | tail -3
  echo
}

run_one /mnt/e/iOS/qemu-a5/iBoot_patched.bin  patched1
run_one /mnt/e/iOS/qemu-a5/iBoot_patched2.bin patched2
