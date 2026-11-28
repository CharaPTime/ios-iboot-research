#!/bin/bash
ART=/mnt/e/iOS/iboot-build/artifacts
L="$ART/ipad4j.log"
echo "== 总行数: $(wc -l < "$L") =="
echo "== read/write 计数 =="
grep -c 'read ' "$L"; grep -c 'write ' "$L"
echo "== 地址 0 的读次数 =="
grep -c 'read  00000000' "$L"
echo
echo "== FMI 6 次写之后的 40 行 =="
awk '/a5-fmi: write 0x0000c = 0x0000000f/{c++} c==2{print; n++} n>40{exit}' "$L"
