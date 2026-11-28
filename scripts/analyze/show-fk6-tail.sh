#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/fk6.log"
echo "行数: $(wc -l < "$L")"
echo "== 最后 40 行 =="
tail -40 "$L"
