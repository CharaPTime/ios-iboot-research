#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build" || exit 1

for tag in a b; do
  if [ "$tag" = a ]; then IMG="$HOME/ipsw/ipad4/iBoot.bin"; M=ipad4; else IMG="$ART/iBoot_p101_p4.bin"; M=ipad4; fi
  echo "########## $tag : $IMG"
  timeout 8 ./qemu-system-arm -M "$M" -m 1024 \
    -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
    -device loader,addr=0x9ff00040,cpu-num=0 \
    -display none -monitor none -serial file:"$ART/eir-$tag-serial.txt" \
    -d unimp -D "$ART/eir-$tag.log" 2> "$ART/eir-$tag-err.txt" || true
  echo "  串口: $(stat -c%s "$ART/eir-$tag-serial.txt") bytes"
  echo "  MMIO: $(grep -c 'a5-' "$ART/eir-$tag.log")"
  echo "  IACK 次数: $(grep -c 'IACK' "$ART/eir-$tag.log")"
  echo "  尾部:"; tail -4 "$ART/eir-$tag.log"
done
