#!/bin/bash
set -e
cd "$HOME/tools" || exit 1
if [ ! -d ghidra_11.3.2_PUBLIC ]; then
  echo "== 解压 =="
  unzip -q ghidra_11.3.2_PUBLIC_20250415.zip
fi
ls -d ghidra_11.3.2_PUBLIC 2>/dev/null || { echo "解压目录不存在"; exit 1; }
echo "== Ghidra 目录 =="
ls ghidra_11.3.2_PUBLIC | head -8
echo
echo "== Java 版本 =="
java -version 2>&1 | head -2
