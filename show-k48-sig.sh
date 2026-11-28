#!/bin/bash
D=/mnt/e/iOS/iboot-build/un1box
F="$D/crates_lighttouch-firmware_src_k48nand.rs"
echo "== 签名相关结构 =="
grep -nE 'NSIG|SIG_FLAGS|whitening|epoch|signature|Signature' "$F" | head -20
echo
echo "== 写 NANDDRIVERSIGN 的代码 =="
grep -n -A12 'NANDDRIVERSIGN\|nand_driver_sign\|fn signature_page' "$F" | head -40
