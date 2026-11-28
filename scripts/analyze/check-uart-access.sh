#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
for f in reg4.log clcd2.log fsm3.log; do
  [ -f "$A/$f" ] || continue
  n=$(grep -c '32500' "$A/$f" 2>/dev/null || echo 0)
  echo "$f: UART(0x32500xxx) 访问 $n 次"
  grep '32500' "$A/$f" 2>/dev/null | head -3
done
