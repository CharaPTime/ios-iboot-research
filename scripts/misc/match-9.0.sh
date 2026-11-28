#!/bin/bash
# 用解密出来的 9.0 镜像做符号恢复（Thumb-2，跳过 0x38 的 ARM 向量表）
D="$HOME/ipsw/dec"
ART=/mnt/e/iOS/iboot-build/artifacts
mkdir -p "$ART"

echo "########## LLB.k93 9.0  vs  我们编的 LLB 对象"
python3 /mnt/e/iOS/iboot-build/sym-match.py "$D/LLB.k93.9.0.bin" thumb \
  "$HOME/iboot/build-fw/build/ipad2-LLB-DEBUG" "$ART/LLB9.symbols.csv" 0x34000000 0x38 | tail -2
echo "--- 前 15 个命中 ---"
awk -F, 'NR>1 && $4 != "-"' "$ART/LLB9.symbols.csv" | head -15

echo
echo "########## iBoot.k93 9.0  vs  我们编的 iBoot 对象"
python3 /mnt/e/iOS/iboot-build/sym-match.py "$D/iBoot.k93.9.0.bin" thumb \
  "$HOME/iboot/build-iboot/build/ipad2-iBoot-DEBUG" "$ART/iBoot9.symbols.csv" 0x9FF00000 0x38 | tail -2
echo "--- 前 15 个命中 ---"
awk -F, 'NR>1 && $4 != "-"' "$ART/iBoot9.symbols.csv" | head -15
