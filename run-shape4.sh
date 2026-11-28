#!/bin/bash
cd "$HOME/iboot" || exit 1
echo "=== shape v4: LLB 9.0（RELEASE 对象） ==="
python3 /mnt/e/iOS/iboot-build/shape-match4.py "$HOME/ipsw/dec/LLB.k93.9.0.bin" thumb \
  build-rel/build/ipad2-LLB-RELEASE /mnt/e/iOS/iboot-build/artifacts/LLB9.shape.csv 0x34000000 0x38 | tail -2
echo
echo "--- 已知精确匹配函数是否找回 ---"
grep -E 'boot_set_stage|prepare_and_jump|platform_quiesce_hardware|platform_disable_keys|interrupt_init' \
  /mnt/e/iOS/iboot-build/artifacts/LLB9.shape.csv
echo
echo "=== shape v4: iBoot 9.0（RELEASE 对象缺失，先用 DEBUG） ==="
python3 /mnt/e/iOS/iboot-build/shape-match4.py "$HOME/ipsw/dec/iBoot.k93.9.0.bin" thumb \
  build-iboot/build/ipad2-iBoot-DEBUG /mnt/e/iOS/iboot-build/artifacts/iBoot9.shape.csv 0x9FF00000 0x38 | tail -2
