#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
sed -n '240,260p' target/arm/tcg/tlb_helper.c
echo "---- tlb_fill 签名 ----"
sed -n '295,310p' target/arm/tcg/tlb_helper.c
