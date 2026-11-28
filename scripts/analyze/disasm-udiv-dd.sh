#!/bin/bash
IMG=/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin
TMP=/tmp/udiv.bin
dd if="$IMG" of="$TMP" bs=1 skip=$((0x34410)) count=$((0x80)) status=none
ls -l "$TMP"
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb "$TMP" 2>&1 | tail -32
