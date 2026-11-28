#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== Makefile =="
head -40 Makefile
echo
echo "== SConstruct 前 40 行 =="
head -40 SConstruct
echo
echo "== 平台 SConscript 示例 =="
head -25 plat-s5l8920/SConscript 2>/dev/null
