#!/bin/bash
cd "$HOME/qemu-a5" || exit 1
echo "== target/arm/Kconfig: ARM_V* symbols =="
grep -n "^config ARM_V" target/arm/Kconfig
echo
echo "== hw/arm/Kconfig: what other machines select =="
grep -n -B2 -A6 "^config ARM_VIRT" hw/arm/Kconfig | head -20
echo
echo "== existing apple machines (qemu-ios) =="
grep -n "^config .*APPLE" hw/arm/Kconfig hw/*/Kconfig 2>/dev/null | head -20
