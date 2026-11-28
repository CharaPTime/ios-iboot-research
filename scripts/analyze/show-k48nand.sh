#!/bin/bash
D=/mnt/e/iOS/iboot-build/un1box
echo "== k48nand.rs 头部（前 40 行）=="
head -40 "$D/crates_lighttouch-firmware_src_k48nand.rs"
echo
echo "== 几何/页/块 相关常量 =="
grep -nE 'PAGE|BLOCK|page_size|block_size|0x4000|syscfg|SYS|CNTB|signature' "$D/crates_lighttouch-firmware_src_k48nand.rs" | head -25
