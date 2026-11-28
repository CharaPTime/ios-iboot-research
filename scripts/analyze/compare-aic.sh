#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
for f in eir-b.log ipad4j.log; do
  echo "== $f"
  [ -f "$A/$f" ] || { echo "  (缺)"; continue; }
  echo "  行数: $(wc -l < "$A/$f")"
  echo "  timer expired: $(grep -c 'timer expired' "$A/$f")"
  echo "  IACK: $(grep -c 'IACK' "$A/$f")"
  echo "  aic write: $(grep -c 'a5-aic: write' "$A/$f")"
  echo "  尾部 3 行:"; tail -3 "$A/$f"
done
