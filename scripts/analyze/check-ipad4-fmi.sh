#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
for f in ipad4-cp15.log ipad4-rsa.log ipad4-udiv.log; do
  [ -f "$A/$f" ] || continue
  echo "== $f =="
  echo "  FMI 访问: $(grep -c 'a5-fmi' "$A/$f" || echo 0)"
  echo "  FMC 命令: $(grep -c 'CMD 0x' "$A/$f" || echo 0)"
  echo "  访问最多的 8 个地址:"
  grep -oE 'a5-unimp: (read|write) +[0-9a-f]+' "$A/$f" | awk '{print $3}' | sort | uniq -c | sort -rn | head -8
  echo
done
