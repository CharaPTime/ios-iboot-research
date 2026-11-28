#!/bin/bash
cd "$HOME/qemu-a5" || exit 1
echo "== all config symbols in target/arm/Kconfig =="
grep -n "^config " target/arm/Kconfig
echo
echo "== PL310 defined? =="
grep -rn "^config PL310" hw/ || echo "PL310 not found"
