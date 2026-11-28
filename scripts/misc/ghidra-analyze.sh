#!/bin/bash
# 用 Ghidra 无头分析 iPad 2 的 iBoot（ARM:LE:32:v7，基址 0x9ff00000）
set -e
GH="$HOME/tools/ghidra_11.3.2_PUBLIC"
PROJ="$HOME/ghidra_proj"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
SCRIPT_DIR=/mnt/e/iOS/iboot-build/ghidra_scripts
OUT=/mnt/e/iOS/iboot-build/artifacts/ghidra_funcs.txt

mkdir -p "$PROJ"
export GHIDRA_DUMP_OUT="$OUT"

# 脚本目录要是 Ghidra 能读的路径（WSL 下 /mnt/e 可以）
"$GH/support/analyzeHeadless" "$PROJ" ipad2 \
  -import "$IMG" \
  -processor "ARM:LE:32:v7" \
  -loader BinaryLoader \
  -loader-baseAddr 0x9ff00000 \
  -scriptPath "$SCRIPT_DIR" \
  -postScript DumpFuncs.java \
  -deleteProject 2>&1 | tail -40

echo
echo "== 导出结果 =="
ls -l "$OUT" 2>/dev/null && head -5 "$OUT" && echo "函数总数: $(($(wc -l < "$OUT") - 1))"
