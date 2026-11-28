#!/bin/bash
set -e
cd "$HOME"
if [ ! -d FreeiBoot-master ]; then
  tar xzf freeiboot.tar.gz
fi
cd FreeiBoot-master
echo "== 顶层 =="
ls | head -30
echo
echo "== README 编译说明 =="
sed -n '/Compiling/,/^$/p' README.md | head -40
echo
echo "== SConstruct 里的工具链 =="
grep -nE 'gcc|arm-|toolchain|PREFIX|env\[' SConstruct | head -20
