#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
echo "== 最后 15 条 MMIO =="
grep 'a5-' "$A/rsa.log" | tail -15
echo
echo "== UART 相关 =="
grep -n '3250' "$A/rsa.log" | head -5
