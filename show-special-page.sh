#!/bin/bash
D=/mnt/e/iOS/iboot-build/un1box
F="$D/crates_lighttouch-firmware_src_k48nand.rs"
echo "== special_page 函数 =="
grep -n -A30 'fn special_page' "$F" | head -45
