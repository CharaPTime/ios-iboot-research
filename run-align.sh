#!/bin/bash
cd "$HOME/iboot" || exit 1
B="$PWD/build-iboot-rel"
ART=/mnt/e/iOS/iboot-build/artifacts

# 重新导出一份干净的链接顺序（跳过 -p 的噪声行）
grep -E '^/' "$B/link_order.txt" > "$B/link_order.clean" 2>/dev/null || true
if [ ! -s "$B/link_order.clean" ]; then
  echo "link_order.txt 不可用，重新生成"
  bash /mnt/e/iOS/iboot-build/dump-linkorder.sh
  grep -E '^/' "$B/link_order.txt" > "$B/link_order.clean"
fi
echo "link order entries: $(wc -l < "$B/link_order.clean")"

python3 /mnt/e/iOS/iboot-build/align-order.py \
  "$HOME/ipsw/dec/iBoot.k93.9.0.bin" 0x9FF00000 \
  "$B/build/ipad2-iBoot-RELEASE" "$B/link_order.clean" \
  "$ART/iBoot9.0.symbols.csv" "$ART/iBoot9.aligned.csv"
