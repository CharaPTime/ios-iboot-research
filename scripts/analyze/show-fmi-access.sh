#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
echo "== FMI 的 24 次访问 =="
grep 'a5-fmi' "$A/fmi2.log" | head -30
