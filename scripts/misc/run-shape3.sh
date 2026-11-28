#!/bin/bash
cd "$HOME/iboot" || exit 1
echo "=== shape v3: LLB 9.0 ==="
python3 /mnt/e/iOS/iboot-build/shape-match3.py "$HOME/ipsw/dec/LLB.k93.9.0.bin" thumb \
  build-rel/build/ipad2-LLB-RELEASE /tmp/LLB9.shape3.csv 0x34000000 0x38 | tail -2
echo "--- 已知可精确匹配的函数是否被找回 ---"
grep -E 'boot_set_stage|prepare_and_jump|platform_quiesce_hardware|platform_disable_keys' /tmp/LLB9.shape3.csv
echo
echo "--- 命中样本（前 12）---"
awk -F, 'NR>1 && $4 != "-"' /tmp/LLB9.shape3.csv | head -12
