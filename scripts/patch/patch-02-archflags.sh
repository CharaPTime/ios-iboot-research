#!/bin/bash
# Patch 02: -arch is an Apple-driver-only flag; drop it for --target=arm-none-eabi.
# Only touches the WSL build copy.
set -e
cd "$HOME/iboot"
sed -i 's/^GLOBAL_ALLFLAGS[[:space:]]*+= -arch \$(ARM_ARCH) \$(addprefix -D,\$(ARM_ARCH_OPTIONS))/GLOBAL_ALLFLAGS\t\t+= $(addprefix -D,$(ARM_ARCH_OPTIONS))/' arch/arm/rules.mk
grep -n "GLOBAL_ALLFLAGS" arch/arm/rules.mk
echo "patched arch/arm/rules.mk"
