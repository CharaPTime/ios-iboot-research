#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
echo "== mk8900image/SConscript =="
cat mk8900image/SConscript
echo
echo "== 宿主环境定义 =="
ls scons/
grep -rn "HostEnvironment\|henv" scons/*.SConscript SConstruct | head -10
