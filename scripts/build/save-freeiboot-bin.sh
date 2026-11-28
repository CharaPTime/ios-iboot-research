#!/bin/bash
set -e
mkdir -p /mnt/e/iOS/iboot-build/artifacts
cp "$HOME/FreeiBoot-master/ipad_1g_openiboot.bin" /mnt/e/iOS/iboot-build/artifacts/
cp "$HOME/FreeiBoot-master/ipad_1g_openiboot" /mnt/e/iOS/iboot-build/artifacts/ 2>/dev/null || true
ls -l /mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot*
file /mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot.bin
arm-none-eabi-objdump -f /mnt/e/iOS/iboot-build/artifacts/ipad_1g_openiboot 2>/dev/null | head -8
