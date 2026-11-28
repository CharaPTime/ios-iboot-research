#!/bin/bash
cd "$HOME/qemu-8.2.0" || exit 1
sed -n '160,200p' target/arm/tcg/tlb_helper.c
