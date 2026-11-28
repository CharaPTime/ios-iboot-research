#!/bin/bash
IMG=/mnt/e/iOS/iboot-build/artifacts/iBoot_p101_p4.bin
ls -l "$IMG"
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --start-address=0x34410 --stop-address=0x34470 "$IMG" 2>&1 | tail -30
