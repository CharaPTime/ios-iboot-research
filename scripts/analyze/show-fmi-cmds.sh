#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/step-iBoot.bin.log"
echo "== FMI 访问（最后 25 条）=="
grep 'a5-fmi' "$L" | tail -25
echo
echo "== CMD 写入次数 =="
grep -c 'CMD' "$L" || echo 0
